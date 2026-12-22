import Foundation

/// Turns copied web formatting into Markdown. Returns nil whenever the plain text is the safer thing to keep.
public enum MarkdownFromHTML {
    static let maxBytes = 1_000_000
    static let maxTags = 5_000
    static let maxDepth = 100

    public static func convert(_ html: String, plainText: String?) -> String? {
        if let plainText, plainText.utf8.count > 2 * maxBytes || looksLikeMarkdown(plainText) { return nil }
        guard html.utf8.count <= maxBytes,
              let body = HTMLFragment.parse(html, maxTags: maxTags, maxDepth: maxDepth)
        else { return nil }

        var renderer = Renderer(outputBudget: 10 * html.utf8.count + 65_536)
        let markdown = renderer.blocks(body).joined(separator: "\n\n")
        guard !renderer.gaveUp, !markdown.isEmpty,
              plainText == nil || (renderer.foundFormatting && !renderer.isOnlyCodeOrTable)
        else { return nil }
        // The same characters in the same order, or keep the plain text: nothing hidden, nothing lost.
        if let plainText {
            guard keepsWords(of: plainText, in: renderer.visibleText),
                  keepsIndentation(of: plainText, in: renderer)
            else { return nil }
        }
        return markdown
    }

    private static func looksLikeMarkdown(_ text: String) -> Bool {
        text.contains(/(?m)^(?:#{1,6} |```|> )|\*\*[^*\n]+\*\*|\]\(https?:/)
    }

    /// The same characters, with a break everywhere the plain text has one. Pages can put words on separate lines with
    /// styles this parser doesn't follow, which would otherwise join them.
    private static func keepsWords(of plainText: String, in visibleText: String) -> Bool {
        let expected = comparable(plainText), actual = comparable(visibleText)
        return expected.count == actual.count && zip(expected, actual).allSatisfy { expected, actual in
            expected.scalar == actual.scalar && (actual.startsWord || !expected.startsWord)
        }
    }

    /// Ignores invisible characters, case and list markers, which browsers write differently.
    private static func comparable(_ text: String) -> [(scalar: Unicode.Scalar, startsWord: Bool)] {
        var result: [(scalar: Unicode.Scalar, startsWord: Bool)] = []
        for line in text.lowercased().unicodeScalars.split(whereSeparator: { $0 == "\n" || $0 == "\r" }) {
            var startsWord = true
            for scalar in withoutListMarker(line.drop(while: \.properties.isWhitespace)) {
                if scalar.properties.isWhitespace {
                    startsWord = true
                } else if ![.control, .format].contains(scalar.properties.generalCategory) {
                    result.append((scalar, startsWord))
                    startsWord = false
                }
            }
        }
        return result
    }

    /// Indented lines are almost always code, however the page or editor marked them up. Each must have been kept in a
    /// code block. Browsers also indent list items, and start a table row with a tab when its first cell is empty.
    private static func keepsIndentation(of plainText: String, in renderer: Renderer) -> Bool {
        let codeLines = Set(renderer.codeLines.map(trimmedLine))
        var rowsWithoutFirstCell = renderer.rowsWithoutFirstCell
        return plainText.split(whereSeparator: \.isNewline).allSatisfy { line in
            let line = trimmedLine(line)
            guard line.hasPrefix("  ") || line.hasPrefix("\t"), !codeLines.contains(line) else { return true }
            let content = line.unicodeScalars.drop(while: \.properties.isWhitespace)
            if content.isEmpty || (renderer.foundList && withoutListMarker(content).count != content.count) { return true }
            rowsWithoutFirstCell -= 1
            return line.hasPrefix("\t") && rowsWithoutFirstCell >= 0
        }
    }

    private static func trimmedLine(_ line: Substring) -> String {
        let scalars = line.unicodeScalars.map { $0 == "\u{A0}" ? " " : $0 }
        let end = scalars.lastIndex { !$0.properties.isWhitespace }.map { $0 + 1 } ?? 0
        return String(String.UnicodeScalarView(scalars[..<end]))
    }

    /// Drops one leading "•" or "12." that is followed by a space or the end of the line.
    private static func withoutListMarker(_ line: Substring.UnicodeScalarView) -> Substring.UnicodeScalarView {
        let digits = line.prefix(10).prefix { ("0"..."9").contains($0) }
        var rest = line.dropFirst(digits.count)
        let markers: Set<Unicode.Scalar> = digits.isEmpty
            ? ["•", "◦", "▪", "▫", "‣", "●", "○", "■", "*", "-"]
            : [".", ")"]
        guard digits.count < 10, let marker = rest.popFirst(), markers.contains(marker),
              rest.first?.properties.isWhitespace ?? true
        else { return line }
        return rest
    }
}

private struct Renderer {
    init(outputBudget: Int) {
        self.outputBudget = outputBudget
    }

    /// Indenting nested lists and quotes can multiply long text, so stop once this many bytes were written.
    var outputBudget: Int
    var gaveUp = false
    var foundFormatting = false
    var foundList = false
    var rowsWithoutFirstCell = 0
    var visibleText = ""
    var codeLines: [Substring] = []
    private var codeOrTableCount = 0
    private var foundOtherText = false
    private var tableDepth = 0

    private static let blockTags: Set<String> = [
        "p", "div", "h1", "h2", "h3", "h4", "h5", "h6", "ul", "ol", "li", "blockquote", "pre", "table", "hr", "dl", "dt", "dd", "center",
    ]
    private static let ignoredTags: Set<String> = ["script", "style", "title", "head", "noscript", "textarea", "select"]

    /// Code pastes best as it was, and spreadsheet cells need their tabs.
    var isOnlyCodeOrTable: Bool { codeOrTableCount == 1 && !foundOtherText }

    mutating func blocks(_ parent: XMLNode, keepsSpace: Bool = false) -> [String] {
        blocks(in: parent.children ?? [], keepsSpace: keepsSpace)
    }

    private mutating func blocks(in nodes: [XMLNode], keepsSpace: Bool) -> [String] {
        var result: [String] = []
        var line = ""
        func flushed(_ line: String) -> [String] {
            let text = line.trimmingCharacters(in: .whitespacesAndNewlines)
            return text.isEmpty ? [] : [text]
        }
        for child in nodes where !gaveUp {
            guard let element = child as? XMLElement, let tag = element.name, containsBlock(element) else {
                line += inline(child, keepsSpace: keepsSpace)
                continue
            }
            result += flushed(line)
            line = ""
            visibleText += "\n"
            let keeps = keepsSpace || Self.keepsSpace(element)
            if tag != "pre", Self.isCodeEditorBlock(element) || (keeps && Self.hasCodeFont(element) && !containsCodeBlock(element)) { gaveUp = true }
            switch tag {
            case "h1", "h2", "h3", "h4", "h5", "h6":
                let text = inlineChildren(element, keepsSpace: false, bold: true).split(whereSeparator: \.isWhitespace).joined(separator: " ")
                if !text.isEmpty {
                    foundFormatting = true
                    result.append(String(repeating: "#", count: Int(tag.dropFirst())!) + " " + text)
                }
            case "ul", "ol":
                let text = list(element, isOrdered: tag == "ol", keepsSpace: keeps)
                if !text.isEmpty { result.append(text) }
            case "blockquote":
                let text = blocks(element, keepsSpace: keeps).joined(separator: "\n\n")
                if !text.isEmpty {
                    foundFormatting = true
                    guard spend(text) else { return [] }
                    result.append(text.components(separatedBy: "\n").map { $0.isEmpty ? ">" : "> " + $0 }.joined(separator: "\n"))
                }
            case "pre":
                result.append(codeBlock(element))
            case "table":
                result += table(element)
            case "hr":
                result.append("---")
            default:
                result += blocks(element, keepsSpace: keeps)
            }
            visibleText += "\n"
        }
        return result + flushed(line)
    }

    /// Returns false, and abandons the conversion, once the budget is used up.
    private mutating func spend(_ text: String) -> Bool {
        outputBudget -= text.utf8.count
        if outputBudget < 0 { gaveUp = true }
        return !gaveUp
    }

    private func containsBlock(_ element: XMLElement) -> Bool {
        if let tag = element.name, Self.blockTags.contains(tag) { return true }
        return (element.children ?? []).contains { ($0 as? XMLElement).map(containsBlock) ?? false }
    }

    private func containsCodeBlock(_ element: XMLElement) -> Bool {
        (element.children ?? []).contains { child in
            child.name == "pre" || (child as? XMLElement).map(containsCodeBlock) == true
        }
    }

    private mutating func list(_ element: XMLElement, isOrdered: Bool, keepsSpace: Bool) -> String {
        let start = Int(element.attribute(forName: "start")?.stringValue ?? "") ?? 1
        // Markdown allows at most nine digits.
        var number = (0...999_000_000).contains(start) ? start : 1
        var lines: [String] = []
        for case let child as XMLElement in element.children ?? [] {
            // Some editors nest a list directly inside a list instead of inside its item.
            let isItem = child.name == "li"
            visibleText += "\n"
            if isItem, let value = Int(child.attribute(forName: "value")?.stringValue ?? ""), (0...999_000_000).contains(value) {
                number = value
            }
            var text = ""
            for block in blocks(in: isItem ? child.children ?? [] : [child], keepsSpace: keepsSpace) {
                let startsList = block.hasPrefix("- ") || block.prefixMatch(of: /\d+\.[ ]/) != nil
                text += (text.isEmpty ? "" : startsList ? "\n" : "\n\n") + block
            }
            guard !text.isEmpty else { continue }
            guard spend(text) else { return "" }
            foundList = true
            foundFormatting = true
            let marker = !isItem ? "  " : isOrdered ? "\(number). " : "- "
            if isItem { number += 1 }
            let indent = String(repeating: " ", count: marker.count)
            lines.append(marker + text.components(separatedBy: "\n").enumerated().map { $0 == 0 || $1.isEmpty ? $1 : indent + $1 }.joined(separator: "\n"))
        }
        return lines.joined(separator: "\n")
    }

    private mutating func codeBlock(_ element: XMLElement) -> String {
        foundFormatting = true
        let code = rawText(element).trimmingCharacters(in: .newlines)
        if tableDepth == 0, !code.allSatisfy(\.isWhitespace) { codeOrTableCount += 1 }
        visibleText += code
        codeLines += code.split(whereSeparator: \.isNewline)
        let classes = [element, element.elements(forName: "code").first].compactMap { $0?.attribute(forName: "class")?.stringValue }.joined(separator: " ")
        let language = classes.firstMatch(of: /(?:language|lang)-([\w+#-]+)/).map { String($0.output.1) } ?? ""
        // One more backtick than the longest run in the code, found in a single pass.
        var longestRun = 0, run = 0
        for byte in code.utf8 {
            run = byte == UInt8(ascii: "`") ? run + 1 : 0
            longestRun = max(longestRun, run)
        }
        let fence = String(repeating: "`", count: max(3, longestRun + 1))
        return "\(fence)\(language)\n\(code)\n\(fence)"
    }

    /// The node's text as written. Some pages put each line of code in its own block, so those start and end a line.
    private func rawText(_ node: XMLNode) -> String {
        var text = ""
        appendRawText(of: node, to: &text)
        return text
    }

    private func appendRawText(of node: XMLNode, to text: inout String) {
        if node.kind == .text {
            text += (node.stringValue ?? "").replacingOccurrences(of: "\u{A0}", with: " ")
        } else if node.name == "br" {
            text += "\n"
        } else {
            let isBlock = node.name.map(Self.blockTags.contains) == true
            func startLine() {
                if isBlock, !text.isEmpty, text.utf8.last != UInt8(ascii: "\n") { text += "\n" }
            }
            startLine()
            for child in node.children ?? [] { appendRawText(of: child, to: &text) }
            startLine()
        }
    }

    private mutating func table(_ element: XMLElement) -> [String] {
        let visibleCount = visibleText.utf8.count
        tableDepth += 1
        defer {
            tableDepth -= 1
            let hasText = visibleText.utf8.dropFirst(visibleCount).contains { $0 > UInt8(ascii: " ") }
            if tableDepth == 0, hasText { codeOrTableCount += 1 }
        }
        // Only this table's own rows. A nested table is rendered with its cell, once.
        let rows = (element.children ?? []).flatMap { child in
            ["thead", "tbody", "tfoot"].contains(child.name) ? child.children ?? [] : [child]
        }.filter { $0.name == "tr" }
        guard rows.count > 1 else {
            // One row is usually page layout, so keep each cell apart instead of drawing a table.
            let cells = rows.first?.children?.filter { ["td", "th"].contains($0.name) } ?? []
            return cells.isEmpty ? blocks(element) : cells.flatMap { cell in
                visibleText += "\n"
                return blocks(cell)
            }
        }
        var lines: [String] = []
        let codeLineCount = codeLines.count
        for row in rows {
            let cells = (row.children ?? []).filter { ["td", "th"].contains($0.name) }.map { cell in
                visibleText += "\n"
                return blocks(cell).joined(separator: " ").replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "|", with: "\\|", options: .literal)
            }
            if cells.first?.isEmpty == true { rowsWithoutFirstCell += 1 }
            lines.append("| " + cells.joined(separator: " | ") + " |")
            if lines.count == 1 { lines.append("|" + String(repeating: " --- |", count: cells.count)) }
        }
        // Table cells hold one line, which would flatten a code block.
        if codeLines.count > codeLineCount + rows.count { gaveUp = true }
        foundFormatting = true
        let text = lines.joined(separator: "\n")
        return spend(text) ? [text] : []
    }

    private mutating func inlineChildren(_ node: XMLNode, keepsSpace: Bool, bold: Bool = false, italic: Bool = false) -> String {
        var result = ""
        for child in node.children ?? [] {
            result += inline(child, keepsSpace: keepsSpace, bold: bold, italic: italic)
        }
        return result
    }

    private mutating func inline(_ node: XMLNode, keepsSpace: Bool, bold: Bool = false, italic: Bool = false) -> String {
        if node.kind == .text {
            let text = (node.stringValue ?? "").replacingOccurrences(of: "\u{A0}", with: " ")
            if tableDepth == 0, !foundOtherText, !text.allSatisfy(\.isWhitespace) { foundOtherText = true }
            let followsSpace = visibleText.unicodeScalars.last?.properties.isWhitespace == true
            visibleText += text
            guard !keepsSpace else { return text }
            // Neighbouring tags can both hold the space between two words. HTML shows one.
            let line = Self.collapsed(text)
            return followsSpace && line.hasPrefix(" ") ? String(line.dropFirst()) : line
        }
        guard let element = node as? XMLElement, let tag = element.name, !Self.ignoredTags.contains(tag) else { return "" }
        if tag == "br" {
            visibleText += "\n"
            return "\n"
        }
        if tag == "code" || tag == "kbd" {
            let code = rawText(element)
            visibleText += code
            guard !code.allSatisfy(\.isWhitespace) else { return code }
            if tableDepth == 0 { codeOrTableCount += 1 }
            foundFormatting = true
            return code.unicodeScalars.contains("`") ? "`` \(code) ``" : "`\(code)`"
        }

        let style = (element.attribute(forName: "style")?.stringValue ?? "").lowercased().filter { !$0.isWhitespace }
        let weight = style.isEmpty ? nil : style.firstMatch(of: /font-weight:(\w+)/).map { String($0.output.1) }
        let isBold = weight.map { ["bold", "bolder", "600", "700", "800", "900"].contains($0) } ?? ["b", "strong"].contains(tag)
        let isItalic = style.contains("font-style:italic") || (["i", "em"].contains(tag) && !style.contains("font-style:normal"))
        let addsBold = isBold && !bold, addsItalic = isItalic && !italic
        var text = inlineChildren(
            element, keepsSpace: keepsSpace || Self.keepsSpace(element), bold: bold || isBold, italic: italic || isItalic
        )
        if addsItalic { text = wrap(text, "*") }
        if addsBold { text = wrap(text, "**") }
        if tag == "a", let link = Self.webLink(element), !text.allSatisfy(\.isWhitespace),
           text.trimmingCharacters(in: .whitespaces) != link {
            foundFormatting = true
            text = "[" + text.replacingOccurrences(of: "\n", with: " ") + "](" + link + ")"
        }
        return text
    }

    /// Markdown ignores emphasis markers with a space just inside them, so spaces move outside.
    private mutating func wrap(_ text: String, _ marker: String) -> String {
        let core = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !core.isEmpty, !core.contains("\n"), let range = text.range(of: core, options: .literal) else { return text }
        foundFormatting = true
        return text[..<range.lowerBound] + marker + core + marker + text[range.upperBound...]
    }

    private static func collapsed(_ text: String) -> String {
        var result = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            let isSpace = scalar == " " || scalar == "\t" || scalar == "\n" || scalar == "\r"
            if !isSpace { result.append(scalar) } else if result.last != " " { result.append(" ") }
        }
        return String(result)
    }

    private static func webLink(_ element: XMLElement) -> String? {
        // Browsers drop tabs and line breaks in links. Anything else that could end the link early means no link.
        guard let rawHref = element.attribute(forName: "href")?.stringValue else { return nil }
        let href = String(String.UnicodeScalarView(rawHref.unicodeScalars.filter { !["\t", "\n", "\r"].contains($0) }))
            .trimmingCharacters(in: .whitespaces)
        guard ["http://", "https://", "mailto:"].contains(where: href.lowercased().hasPrefix),
              !href.unicodeScalars.contains(where: { scalar in
                  let isUnsafe = ["<", ">", "\\"].contains(scalar) || scalar.properties.isWhitespace && scalar != " "
                  return isUnsafe || [.control, .format].contains(scalar.properties.generalCategory)
              })
        else { return nil }
        // Scalar by scalar, like the check above. String replacement skips a bracket that has an accent on it.
        return href.unicodeScalars.map { scalar in
            switch scalar {
            case " ": "%20"
            case "(": "%28"
            case ")": "%29"
            default: String(scalar)
            }
        }.joined()
    }

    /// Code editors copy each line as a block inside one `white-space: pre` block. Paragraph breaks would ruin it.
    private static func isCodeEditorBlock(_ element: XMLElement) -> Bool {
        guard let style = element.attribute(forName: "style")?.stringValue else { return false }
        return style.contains(/white-space:\s*pre\s*(?:;|!|$)/)
            || (style.contains(/white-space-collapse:\s*preserve/) && style.contains(/text-wrap(?:-mode)?:\s*nowrap/))
    }

    private static func hasCodeFont(_ element: XMLElement) -> Bool {
        let style = element.attribute(forName: "style")?.stringValue?.lowercased() ?? ""
        return style.split(separator: ";").contains { rule in
            guard rule.contains("font-family") else { return false }
            let fonts = rule.replacing("monotype", with: "")
            return ["mono", "menlo", "consolas", "courier"].contains(where: fonts.contains)
        }
    }

    private static func keepsSpace(_ element: XMLElement) -> Bool {
        guard let style = element.attribute(forName: "style")?.stringValue, style.contains("white-space") else { return false }
        return style.contains(/white-space(?:-collapse)?:\s*(?:pre|break-spaces|preserve)/)
    }
}
