import Foundation
import SwiftUI
import StowbarCore

/// Shows saved text the way it will look, not the Markdown it is stored as. Only the preview changes:
/// copying always gives the text exactly as saved.
enum StashPreview {
    /// Cards show a few lines, so long items are cut before any formatting work.
    private static let characterLimit = 1_500

    static func text(for item: StashItem, lineLimit: Int = 12) -> AttributedString {
        var lines = lines(in: item.text, limit: lineLimit)

        if let title = item.title {
            let ends = title.last.map { ".!?:…".contains($0) } == true
            var lead = AttributedString(ends || lines.isEmpty ? title : "\(title).")
            lead.font = .body.weight(.semibold)
            let body = lines.first.map { String($0.characters) }
            if body?.hasPrefix(title) == true {
                lines[0] = emphasised(lines[0], prefix: title.count)
            } else if let first = lines.first {
                lines[0] = lead + AttributedString(" ") + first
            } else {
                lines = [lead]
            }
        } else if lines.isEmpty {
            // Nothing but Markdown symbols. A card must never look blank.
            lines = [AttributedString(item.displayTitle)]
        }

        return lines.enumerated().reduce(into: AttributedString()) { result, line in
            if line.offset > 0 {
                result += AttributedString("\n")
            }
            result += line.element
        }
    }

    private static func emphasised(_ line: AttributedString, prefix: Int) -> AttributedString {
        var line = line
        let end = line.index(line.startIndex, offsetByCharacters: prefix)
        line[line.startIndex..<end].font = .body.weight(.semibold)
        return line
    }

    private static func lines(in text: String, limit: Int) -> [AttributedString] {
        var result: [AttributedString] = []
        var isInFence = false

        for rawLine in text.prefix(characterLimit).split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            guard result.count < limit else {
                break
            }

            var line = String(rawLine)
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let isFence = trimmed.hasPrefix("```") && !trimmed.dropFirst(3).contains("```")
            if !isInFence, !isFence {
                // A fence opened and closed on one line is just code.
                line = line.replacingOccurrences(of: "```", with: "`")
            }
            if isFence {
                isInFence.toggle()
            } else if trimmed.isEmpty {
                continue
            } else if isInFence {
                result.append(code(line))
            } else {
                result.append(block(line))
            }
        }
        return result
    }

    private static func block(_ line: String) -> AttributedString {
        if let heading = line.firstMatch(of: /^#{1,6} +(.+)$/) {
            return inline(String(heading.output.1), bold: true)
        }
        if let bullet = line.firstMatch(of: /^([ \t]*)[\-*+] +(.+)$/) {
            return AttributedString("\(bullet.output.1)• ") + inline(String(bullet.output.2))
        }
        return inline(line)
    }

    private static func code(_ text: String) -> AttributedString {
        var result = AttributedString(text)
        result.font = .callout.monospaced()
        return result
    }

    /// Code, bold, italic, links and `{{blanks}}`. Asterisks only count next to a word, so `a * b` and `**/*.ts` stay as they are.
    private static let pattern = try! NSRegularExpression(pattern: #"""
        `([^`]+)`|\*\*(?=[^\s*/])(.+?)(?<=[^\s*/])\*\*(?!\*)|(?<![\w*/\\])\*(?=[^\s*])([^*]+?)(?<=[^\s*])\*(?![\w*])|(?<![!\w])\[([^\]]+)\]\((?:[^()\s]|\([^()\s]*\))+\)|\{\{[ \t]*([\p{L}_][\p{L}\p{N}_ \-]{0,39}?)[ \t]*\}\}
        """#.trimmingCharacters(in: .whitespacesAndNewlines))

    private static func inline(_ text: String, bold: Bool = false, italic: Bool = false) -> AttributedString {
        var result = AttributedString()
        var position = text.startIndex

        func plain(_ range: Range<String.Index>) -> AttributedString {
            var piece = AttributedString(String(text[range]))
            if bold || italic {
                let font = Font.body.weight(bold ? .semibold : .regular)
                piece.font = italic ? font.italic() : font
            }
            return piece
        }

        for match in pattern.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let whole = Range(match.range, in: text) else {
                continue
            }
            result += plain(position..<whole.lowerBound)
            position = whole.upperBound

            let groups = (1...5).map { Range(match.range(at: $0), in: text).map { String(text[$0]) } }
            if let value = groups[0] {
                result += code(value)
            } else if let value = groups[1] {
                result += inline(value, bold: true, italic: italic)
            } else if let value = groups[2] {
                result += inline(value, bold: bold, italic: true)
            } else if let value = groups[3] {
                result += inline(value, bold: bold, italic: italic)
            } else if let value = groups[4] {
                // Thin spaces give the tint some room on each side.
                var blank = AttributedString("\u{2009}\(value)\u{2009}")
                blank.backgroundColor = ShelfStyle.blank
                result += blank
            }
        }
        return result + plain(position..<text.endIndex)
    }
}
