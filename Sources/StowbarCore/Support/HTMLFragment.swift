import Foundation

/// Builds a tree from clipboard HTML in one pass. It never repairs markup by copying nodes, so the tree cannot
/// outgrow the input. It keeps only the attributes Markdown needs and never loads anything.
enum HTMLFragment {
    private static let keptAttributes: Set<String> = ["style", "href", "class", "start", "value"]
    private static let voidTags: Set<String> = [
        "area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "param", "source", "track", "wbr"
    ]
    private static let hiddenTags: Set<String> = ["script", "style", "title", "noscript", "textarea", "template"]
    private static let closesParagraph: Set<String> = [
        "p", "div", "h1", "h2", "h3", "h4", "h5", "h6", "ul", "ol", "blockquote", "pre", "table", "hr", "dl",
        "article", "section"
    ]
    /// Optional end tags: opening one of these closes an open sibling, but not past its container.
    private static let siblings: [String: (closes: Set<String>, container: Set<String>)] = [
        "li": (["li"], ["ul", "ol"]),
        "dt": (["dt", "dd"], ["dl"]),
        "dd": (["dt", "dd"], ["dl"]),
        "td": (["td", "th"], ["tr", "table"]),
        "th": (["td", "th"], ["tr", "table"]),
        "tr": (["tr"], ["table"]),
        "tbody": (["thead", "tbody"], ["table"]),
        "tfoot": (["thead", "tbody"], ["table"])
    ]

    /// Returns nil when there are more than `maxTags` tags and comments, or they nest deeper than `maxDepth`.
    static func parse(_ html: String, maxTags: Int, maxDepth: Int) -> XMLElement? {
        let bytes = Array(html.utf8)
        let root = XMLElement(name: "body")
        var open: [(name: String, element: XMLElement)] = [("body", root)]
        var tagCount = 0
        var index = 0
        var textStart = 0

        func flushText(upTo end: Int) {
            guard textStart < end else { return }
            let text = decoded(bytes[textStart..<end])
            if let node = XMLNode.text(withStringValue: text) as? XMLNode {
                open[open.count - 1].element.addChild(node)
            }
        }
        func close(_ names: Set<String>, within container: Set<String> = []) {
            for position in stride(from: open.count - 1, to: 0, by: -1) {
                if names.contains(open[position].name) {
                    open.removeSubrange(position...)
                    return
                }
                if container.contains(open[position].name) { return }
            }
        }

        while index < bytes.count {
            guard bytes[index] == UInt8(ascii: "<"), index + 1 < bytes.count else {
                index += 1
                continue
            }

            let next = bytes[index + 1]
            if next == UInt8(ascii: "!") || next == UInt8(ascii: "?") {
                // Counted like a tag, because each one can split off another text node.
                tagCount += 1
                guard tagCount <= maxTags else { return nil }
                flushText(upTo: index)
                let isComment = bytes[index...].starts(with: Array("<!--".utf8))
                index = end(of: isComment ? "-->" : ">", in: bytes, from: index + 2)
                textStart = index
                continue
            }

            let isClosing = next == UInt8(ascii: "/")
            let nameStart = index + (isClosing ? 2 : 1)
            guard nameStart < bytes.count, isLetter(bytes[nameStart]) else {
                index += 1
                continue
            }

            flushText(upTo: index)
            tagCount += 1
            guard tagCount <= maxTags else { return nil }
            index = nameStart
            let name = word(in: bytes, at: &index)
            let attributes = attributes(in: bytes, at: &index)
            textStart = index

            if name == "html" || name == "body" { continue }
            if isClosing {
                close([name], within: name == "table" ? [] : ["table"])
                continue
            }
            if hiddenTags.contains(name) {
                index = end(ofHidden: name, in: bytes, from: index)
                textStart = index
                continue
            }

            if closesParagraph.contains(name) { close(["p"], within: ["td", "th", "li", "blockquote", "div"]) }
            if let rule = siblings[name] { close(rule.closes, within: rule.container) }

            let element = XMLElement(name: name)
            for (key, value) in attributes {
                if let attribute = XMLNode.attribute(withName: key, stringValue: value) as? XMLNode {
                    element.addAttribute(attribute)
                }
            }
            open[open.count - 1].element.addChild(element)
            if !voidTags.contains(name) {
                open.append((name, element))
                guard open.count <= maxDepth else { return nil }
            }
        }
        flushText(upTo: bytes.count)
        return root
    }

    private static func isLetter(_ byte: UInt8) -> Bool { (97...122).contains(byte | 0x20) }
    private static func isSpace(_ byte: UInt8) -> Bool { byte == 32 || (9...13).contains(byte) }

    private static func word(in bytes: [UInt8], at index: inout Int) -> String {
        let start = index
        while index < bytes.count, !isSpace(bytes[index]), ![UInt8(ascii: ">"), UInt8(ascii: "/"), UInt8(ascii: "=")].contains(bytes[index]) {
            index += 1
        }
        return String(decoding: bytes[start..<index], as: UTF8.self).lowercased()
    }

    /// Reads to the end of the tag, treating `>` inside quotes as part of the value.
    private static func attributes(in bytes: [UInt8], at index: inout Int) -> [String: String] {
        var result: [String: String] = [:]
        while index < bytes.count, bytes[index] != UInt8(ascii: ">") {
            guard !isSpace(bytes[index]), bytes[index] != UInt8(ascii: "/"), bytes[index] != UInt8(ascii: "=") else {
                index += 1
                continue
            }

            let key = word(in: bytes, at: &index)
            while index < bytes.count, isSpace(bytes[index]) { index += 1 }
            guard index < bytes.count, bytes[index] == UInt8(ascii: "=") else { continue }
            index += 1
            while index < bytes.count, isSpace(bytes[index]) { index += 1 }
            guard index < bytes.count else { break }

            let quote = bytes[index]
            let isQuoted = quote == UInt8(ascii: "\"") || quote == UInt8(ascii: "'")
            if isQuoted { index += 1 }
            let start = index
            while index < bytes.count, isQuoted ? bytes[index] != quote : !isSpace(bytes[index]) && bytes[index] != UInt8(ascii: ">") {
                index += 1
            }
            // Styles are read again at each level, so skip absurdly long ones.
            let isUsable = key == "href" || index - start <= 8_192
            if isUsable, keptAttributes.contains(key), result[key] == nil {
                result[key] = decoded(bytes[start..<index])
            }
            if isQuoted, index < bytes.count { index += 1 }
        }
        if index < bytes.count { index += 1 }
        return result
    }

    private static func end(of marker: String, in bytes: [UInt8], from start: Int) -> Int {
        let marker = Array(marker.utf8)
        var index = start
        while index + marker.count <= bytes.count {
            if bytes[index] == marker[0], bytes[index..<(index + marker.count)].elementsEqual(marker) {
                return index + marker.count
            }
            index += 1
        }
        return bytes.count
    }

    private static func end(ofHidden name: String, in bytes: [UInt8], from start: Int) -> Int {
        let marker = Array("</\(name)".utf8)
        var index = start
        while index + marker.count <= bytes.count {
            if bytes[index] == marker[0], zip(bytes[index...], marker).allSatisfy({ $0 == $1 || $0 | 0x20 == $1 }) {
                return end(of: ">", in: bytes, from: index)
            }
            index += 1
        }
        return bytes.count
    }

    private static let entities = [
        "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": "\u{A0}", "ndash": "–", "mdash": "—",
        "lsquo": "‘", "rsquo": "’", "ldquo": "“", "rdquo": "”", "hellip": "…", "bull": "•", "copy": "©"
    ]

    /// Browsers write almost every character directly. An unknown entity stays as written, which makes the
    /// caller's word check fall back to plain text.
    private static func decoded(_ bytes: ArraySlice<UInt8>) -> String {
        let text = String(decoding: bytes, as: UTF8.self)
        guard text.contains("&") else { return text }

        return text.replacing(/&(#[xX][0-9a-fA-F]{1,6}|#[0-9]{1,7}|[A-Za-z]{2,8});/) { match in
            let entity = match.output.1
            guard entity.first == "#" else { return entities[String(entity)] ?? String(match.output.0) }
            let digits = entity.dropFirst()
            let value = digits.first?.lowercased() == "x" ? UInt32(digits.dropFirst(), radix: 16) : UInt32(digits)
            guard let value, value != 0, let scalar = Unicode.Scalar(value) else { return String(match.output.0) }
            return String(Character(scalar))
        }
    }
}
