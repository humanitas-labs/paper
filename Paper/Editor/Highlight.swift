import AppKit

/// The named colors a highlight can take. The name is what the file
/// holds (`<mark class="green">`), so it reads the same to a person, an
/// agent, and another Markdown reader, which ignores it.
enum HighlightColor: String, CaseIterable {
    case yellow, orange, red, pink, purple, blue, teal, green

    /// The color of a bare `<mark>` and of `==text==`.
    static let standard = HighlightColor.yellow

    /// The tint behind highlighted text: pale under dark ink, deep under
    /// light ink, so the theme's ink stays legible on it.
    var tint: NSColor { Self.tints[self]! }

    /// The full-strength color the picker shows.
    var swatch: NSColor { NSColor(srgbRed: vivid.0, green: vivid.1, blue: vivid.2, alpha: 1) }

    private var vivid: (CGFloat, CGFloat, CGFloat) {
        switch self {
        case .yellow: (1.00, 0.84, 0.04)
        case .orange: (1.00, 0.58, 0.10)
        case .red: (1.00, 0.27, 0.26)
        case .pink: (1.00, 0.33, 0.66)
        case .purple: (0.66, 0.38, 1.00)
        case .blue: (0.24, 0.56, 1.00)
        case .teal: (0.10, 0.84, 0.80)
        case .green: (0.24, 0.83, 0.36)
        }
    }

    /// One instance per color for the life of the app: the layout manager
    /// recognises a highlight's fill by its color, as it does a code chip's.
    private static let tints: [HighlightColor: NSColor] = Dictionary(uniqueKeysWithValues: allCases.map { color in
        let (r, g, b) = color.vivid
        let light = NSColor(srgbRed: r, green: g, blue: b, alpha: color == .yellow ? 0.42 : 0.32)
        let dark = NSColor(srgbRed: r, green: g, blue: b, alpha: 0.36)
        return (color, NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        })
    })

    /// Whether `color` is one of the highlight tints.
    static func isTint(_ color: NSColor) -> Bool {
        tints.values.contains { $0 === color || $0 == color }
    }

    /// The color last picked, yellow at first. Per machine, like zoom; it
    /// is never written to the config.
    static var current: HighlightColor {
        get { UserDefaults.standard.string(forKey: currentKey).flatMap(HighlightColor.init(rawValue:)) ?? standard }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: currentKey) }
    }

    private static let currentKey = "highlightColor"

    /// What Paper writes before highlighted text.
    var open: String { self == Self.standard ? "<mark>" : "<mark class=\"\(rawValue)\">" }
    static let close = "</mark>"
}

/// Highlights in the source, and the edits that make, recolor and remove
/// them. Pure: it computes an edit and never touches a view.
enum Highlight {
    /// `<mark>text</mark>`, with the color as a class. An unknown class is
    /// still a highlight, in the standard color. Stays on one line, and
    /// holds no other tag, as `<u>` does.
    nonisolated static let markPattern = try! NSRegularExpression(
        pattern: #"<mark(?: class="([A-Za-z][A-Za-z0-9 _-]*)")?>([^<\n]+)</mark>"#
    )
    /// `==text==`, as Obsidian, Typora and Bear write a highlight. Read,
    /// never written. The text must touch both markers, so `a == b` and a
    /// `===` rule stay prose.
    nonisolated static let equalsPattern = try! NSRegularExpression(
        pattern: #"(?<![=\w])==(?=[^\s=])([^=\n]+?)(?<=[^\s=])==(?!=)"#
    )

    struct Span: Equatable {
        /// The markers and the text between them.
        var range: NSRange
        /// The highlighted text.
        var content: NSRange
        var color: HighlightColor
    }

    /// The highlights in `range` of `text`, in order.
    nonisolated static func spans(in text: String, range: NSRange) -> [Span] {
        var spans: [Span] = []
        let source = text as NSString
        markPattern.enumerateMatches(in: text, range: range) { match, _, _ in
            guard let match else { return }
            var color = HighlightColor.standard
            if match.range(at: 1).location != NSNotFound {
                let names = source.substring(with: match.range(at: 1)).split(separator: " ")
                color = names.lazy.compactMap { HighlightColor(rawValue: $0.lowercased()) }.first ?? .standard
            }
            spans.append(Span(range: match.range, content: match.range(at: 2), color: color))
        }
        equalsPattern.enumerateMatches(in: text, range: range) { match, _, _ in
            guard let match else { return }
            spans.append(Span(range: match.range, content: match.range(at: 1), color: .standard))
        }
        return spans.sorted { $0.range.location < $1.range.location }
    }

    enum Action: Equatable {
        /// Highlight in this color; text already highlighted is recolored.
        case set(HighlightColor)
        /// Remove the highlight.
        case clear
        /// Highlight in this color, or remove the highlight the selection
        /// sits in.
        case toggle(HighlightColor)
    }

    struct Edit: Equatable {
        var range: NSRange
        var replacement: String
        /// The selection afterwards, in the edited text.
        var selection: NSRange
    }

    /// What an action would act on, for showing it before it is taken.
    struct Target: Equatable {
        /// The text whose highlight changes: its visible characters.
        var content: NSRange
        /// The highlight the selection sits in, when it sits in one.
        var existing: Span?
    }

    /// The paragraph holding `location`, without its line ending.
    private static func line(at location: Int, in text: NSString) -> NSRange {
        var start = 0, end = 0, contentsEnd = 0
        text.getLineStart(&start, end: &end, contentsEnd: &contentsEnd, for: NSRange(location: min(location, text.length), length: 0))
        return NSRange(location: start, length: contentsEnd - start)
    }

    /// Where an action at `selection` lands: the highlight it sits in, the
    /// selected text, or the word under a caret. Nil when the selection
    /// runs past its line (a highlight stays on one) or holds no text.
    static func target(in text: NSString, selection: NSRange) -> Target? {
        // A triple click selects a paragraph with its line ending, and a
        // drag can start on the one before: neither is part of the text.
        var selection = selection
        let breaks = CharacterSet.newlines
        func isBreak(_ index: Int) -> Bool { Unicode.Scalar(text.character(at: index)).map(breaks.contains) ?? false }
        while selection.length > 0, isBreak(NSMaxRange(selection) - 1) { selection.length -= 1 }
        while selection.length > 0, isBreak(selection.location) { selection.location += 1; selection.length -= 1 }
        let line = line(at: selection.location, in: text)
        guard NSMaxRange(selection) <= NSMaxRange(line) else { return nil }
        let spans = spans(in: text as String, range: line)
        // A caret anywhere in a highlight, its markers included, or a
        // selection wholly inside one, is that highlight.
        if let inside = spans.first(where: { $0.range.location <= selection.location && NSMaxRange(selection) <= NSMaxRange($0.range) }) {
            return Target(content: inside.content, existing: inside)
        }
        var range = selection
        if range.length == 0 { range = InlineFormat.wordRange(at: range.location, in: text) }
        // Space at the ends stays outside the markers.
        let space = CharacterSet.whitespaces
        func isSpace(_ index: Int) -> Bool { Unicode.Scalar(text.character(at: index)).map(space.contains) ?? false }
        while range.length > 0, isSpace(range.location) { range.location += 1; range.length -= 1 }
        while range.length > 0, isSpace(NSMaxRange(range) - 1) { range.length -= 1 }
        guard range.length > 0 else { return nil }
        // A selection that crosses a highlight's edge takes all of it.
        for span in spans where NSIntersectionRange(span.range, range).length > 0 {
            range = NSUnionRange(range, span.range)
        }
        return Target(content: range, existing: nil)
    }

    /// The one edit that carries out `action` at `selection`, or nil when
    /// there is nothing to do.
    static func edit(_ action: Action, in text: NSString, selection: NSRange) -> Edit? {
        guard let target = target(in: text, selection: selection) else { return nil }
        if let span = target.existing {
            let inner = text.substring(with: span.content)
            switch action {
            case .clear, .toggle:
                return Edit(range: span.range, replacement: inner, selection: NSRange(location: span.range.location, length: span.content.length))
            case .set(let color):
                let replacement = color.open + inner + HighlightColor.close
                guard replacement != text.substring(with: span.range) else { return nil }
                return Edit(
                    range: span.range, replacement: replacement,
                    selection: NSRange(location: span.range.location + color.open.utf16.count, length: span.content.length)
                )
            }
        }
        // Highlights inside the range come off first, so one never nests
        // in another.
        let range = target.content
        let line = line(at: range.location, in: text)
        var inner = ""
        var cursor = range.location
        var stripped = false
        for span in spans(in: text as String, range: line) where NSIntersectionRange(span.range, range).length > 0 {
            inner += text.substring(with: NSRange(location: cursor, length: span.range.location - cursor))
            inner += text.substring(with: span.content)
            cursor = NSMaxRange(span.range)
            stripped = true
        }
        inner += text.substring(with: NSRange(location: cursor, length: NSMaxRange(range) - cursor))
        switch action {
        case .clear:
            guard stripped else { return nil }
            return Edit(range: range, replacement: inner, selection: NSRange(location: range.location, length: inner.utf16.count))
        case .set(let color), .toggle(let color):
            return Edit(
                range: range, replacement: color.open + inner + HighlightColor.close,
                selection: NSRange(location: range.location + color.open.utf16.count, length: inner.utf16.count)
            )
        }
    }
}
