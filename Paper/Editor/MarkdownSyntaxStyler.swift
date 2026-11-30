#if os(macOS)
import AppKit
#else
import UIKit
#endif

@MainActor
final class MarkdownSyntaxStyler {
    static var baseAttributes: [NSAttributedString.Key: Any] {
        [
            .font: Appearance.bodyFont(),
            .foregroundColor: Appearance.ink,
            .paragraphStyle: Appearance.paragraphStyle(),
            .kern: Appearance.letterSpacing,
        ]
    }

    nonisolated static let headingPattern = try! NSRegularExpression(
        pattern: #"(?m)^(#{1,6})[\t ]+(.+)$"#
    )
    /// `***both***` and `___both___`: bold and italic at once. Matched
    /// before the doubles, which would otherwise take the inner pair and
    /// leave the outer delimiters plain.
    nonisolated static let strongEmphasisPattern = try! NSRegularExpression(
        pattern: #"\*\*\*(?=[^\s*])([^*\n]+?)(?<=\S)\*\*\*|(?<!\w)___(?=\S)([^_\n]+?)(?<=\S)___(?!\w)"#
    )
    /// Following CommonMark, an asterisk run opens only before something
    /// visible and closes only after it, so the marker in `* *Label:* text`
    /// stays a bullet and `2 * 3 * 4` stays literal.
    nonisolated static let strongPattern = try! NSRegularExpression(
        pattern: #"\*\*(?=[^\s*])([^*\n]+?)(?<=\S)\*\*"#
    )
    nonisolated static let emphasisPattern = try! NSRegularExpression(
        pattern: #"(?<!\*)\*(?=[^\s*])([^*\n]+?)(?<=\S)\*(?!\*)"#
    )
    /// The underscore spellings, `__strong__` and `_emphasis_`. Following
    /// CommonMark, an underscore run is a delimiter only at a word boundary
    /// (`\w` includes `_`, so a neighbouring underscore disqualifies it too)
    /// and the content starts and ends with something visible, so
    /// `snake_case_name`, `a_b`, `_leading`, and `trailing_` stay literal.
    /// Asterisks keep their intraword behaviour above.
    nonisolated static let underscoreStrongPattern = try! NSRegularExpression(
        pattern: #"(?<!\w)__(?=\S)([^_\n]+?)(?<=\S)__(?!\w)"#
    )
    nonisolated static let underscoreEmphasisPattern = try! NSRegularExpression(
        pattern: #"(?<!\w)_(?=\S)([^_\n]+?)(?<=\S)_(?!\w)"#
    )
    /// A code span opens and closes with backtick runs of the same length,
    /// so `` ` `` holds a literal backtick; the closer can neither borrow
    /// from nor donate to a neighbouring run.
    nonisolated static let codePattern = try! NSRegularExpression(
        pattern: #"(?<!`)(`+)([^\n]+?)(?<!`)\1(?!`)"#
    )
    /// `$…$`, inline math as GitHub and Pandoc read it: no space just
    /// inside either `$`, the closer not followed by a digit, and a `\$`
    /// literal, so prices (`$5 and $10`) and paths (`$HOME`) stay prose.
    /// A `$` next to another `$` is display syntax, never inline.
    private static let inlineMathPattern = try! NSRegularExpression(
        pattern: #"(?<![\\$])\$(?![\s$])((?:\\.|[^$\\\n])+?)(?<!\s)\$(?![$\d])"#
    )
    /// `[text](destination)`; an image (`![…]`) is left alone.
    nonisolated static let linkPattern = try! NSRegularExpression(
        pattern: #"(?<!!)\[([^\]\n]+)\]\(([^)\s]+)\)"#
    )
    /// An HTML comment, `<!-- … -->`, across lines; one never closed runs
    /// to the end of the document, as a browser reads it.
    nonisolated static let commentPattern = try! NSRegularExpression(
        pattern: #"<!--[\s\S]*?(?:-->|\z)"#
    )
    /// `->` in prose draws as a single arrow off the active paragraph.
    private static let arrowPattern = try! NSRegularExpression(
        pattern: #"(?<![-<])->(?!>)"#
    )
    /// Markdown has no underline syntax; `<u>…</u>` is the portable form.
    nonisolated static let underlinePattern = try! NSRegularExpression(
        pattern: #"<u>([^<\n]+)</u>"#
    )
    /// `~~text~~` strikes through. Only the double tilde counts: a lone `~`
    /// is ordinary prose (`~5 minutes`, `~/.config`).
    nonisolated static let strikethroughPattern = try! NSRegularExpression(
        pattern: #"~~([^~\n]+)~~"#
    )
    /// A block image: `![alt](destination)` alone on its line. An image
    /// inside a sentence is left as typed.
    private static let blockImagePattern = try! NSRegularExpression(
        pattern: #"(?m)^[\t ]*!\[([^\]\n]*)\]\(([^)\s]+)\)[\t ]*$"#
    )
    /// Groups: 1 the marker, 2 the gap after it, 3 a task box (`[ ]`,
    /// `[x]`, `[X]`) when the item is a task, 4 the gap after the box.
    /// Ordered markers are a number (`1.`, `1)`, `1a)`) or a single letter
    /// (`a.`, `A)`), or a Roman numeral up to 39 (`ii.`, `IV)`), as Pandoc's
    /// fancy lists read them (#70); a paragraph
    /// starting `a. ` takes the list reading, as CommonMark's `1. ` does.
    nonisolated static let listMarkerPattern = try! NSRegularExpression(
        // `\S` or end of line: an item freshly continued by Return is just
        // `- ` and must already sit like a list item, not inherit the
        // previous line's indent until its first character. The box needs
        // whitespace (or the line's end) after it, so `- [ ]x` is prose.
        pattern: #"(?m)^(?:[\t ]*(?:>[\t ]?)*)([-+*]|\d+[A-Za-z]?[.)]|(?=[ivx]{2,}[.)])x{0,3}(?:ix|iv|v?i{0,3})[.)]|(?=[IVX]{2,}[.)])X{0,3}(?:IX|IV|V?I{0,3})[.)]|[A-Za-z][.)])([\t ]+)(?:(\[[ xX]\])([\t ]+|$))?(?=\S|$)"#
    )

    /// The room a task item's `[` reserves off the active paragraph: the
    /// circle the text view draws there, and the marker gap after it.
    static var taskBoxReservedWidth: CGFloat { Appearance.taskBoxSize + Appearance.listMarkerGap }

    /// Unordered markers render as Apple Notes' two list kinds: `-` as a
    /// dashed list, `*` and `+` as a bulleted one.
    static func renderedListMarker(for source: String) -> String? {
        switch source {
        case "-": "–"
        case "*", "+": "•"
        default: nil
        }
    }
    private static let blockQuotePattern = try! NSRegularExpression(
        pattern: #"(?m)^([\t ]*(?:>[\t ]?)+)(.*)$"#
    )
    /// A fence line at the margin: three or more backticks or tildes, then
    /// whatever info string follows. Blocks are paired by `fencedBlocks`.
    nonisolated static let fenceLinePattern = try! NSRegularExpression(
        pattern: #"^(`{3,}|~{3,})(.*)$"#
    )

    // MARK: - Edits since the last pass

    /// The characters edited since the last pass, in the current text's
    /// coordinates, and the length change that edit made; the text view's
    /// storage delegate reports them. Two edits before a pass are recorded
    /// as compound, and the next pass is a full one: they are rare (an undo
    /// of a grouped change) and not worth reconciling.
    private var pendingEdit: (range: NSRange, delta: Int)?
    private var pendingIsCompound = false

    /// The fenced blocks and comments as of the last pass. An edit that
    /// leaves them the same outside its own chunk was local; one that
    /// changes them (a fence opened or closed) was not.
    private var styledFences: [NSRange] = []
    private var styledComments: [NSRange] = []

    /// Whether the last pass restyled the whole text; for tests.
    private(set) var lastPassWasFull = true

    func noteEdit(_ range: NSRange, delta: Int) {
        if pendingEdit != nil { pendingIsCompound = true }
        pendingEdit = (range, delta)
    }

    /// Restyles the whole text.
    func apply(to textView: some StyledSurface) {
        guard let storage = textView.surfaceStorage else { return }
        let source = storage.string
        let fullRange = NSRange(location: 0, length: source.utf16.count)
        let fences = Self.fencedBlocks(in: source, range: fullRange)
        let comments = Self.commentRanges(in: source, range: fullRange, fenced: fences)
        apply(to: textView, range: fullRange, fenced: fences, comments: comments)
        textView.surfaceClearCheckingMarksInCode(in: fullRange)
        if textView.surfaceIsPrinting, let page = textView.surfacePrintPage {
            page.apply(to: textView)
        }
        lastPassWasFull = true
    }

    /// Restyles the chunk around the edit the storage delegate reported,
    /// or the whole text when there was none or the edit changed which
    /// fences and comments there are. Every construct but those two is
    /// bounded by blank lines, so a blank-line-delimited run of paragraphs,
    /// widened to any fence or comment it overlaps, restyles to the same
    /// attributes the full pass would set there.
    func applyEdited(to textView: some StyledSurface) {
        guard let storage = textView.surfaceStorage, let edit = pendingEdit, !pendingIsCompound else {
            return apply(to: textView)
        }
        let source = storage.string
        let text = source as NSString
        let fullRange = NSRange(location: 0, length: text.length)
        let fences = Self.fencedBlocks(in: source, range: fullRange)
        let comments = Self.commentRanges(in: source, range: fullRange, fenced: fences)

        // The blocks of the last pass, moved to where the edit left them;
        // one the edit touched is given its old extent plus the change.
        let oldEnd = edit.range.location + edit.range.length - edit.delta
        let shifted = (styledFences + styledComments).compactMap { block -> NSRange? in
            if NSMaxRange(block) <= edit.range.location { return block }
            if block.location >= oldEnd { return NSRange(location: block.location + edit.delta, length: block.length) }
            let end = min(text.length, max(NSMaxRange(block) + edit.delta, NSMaxRange(edit.range)))
            return NSRange(location: block.location, length: max(0, end - block.location))
        }

        var chunk = Self.chunk(around: edit.range.clamped(to: text.length), in: text)
        var widened = true
        while widened {
            widened = false
            for block in fences + comments + shifted where Self.touches(block, chunk) && !Self.contains(chunk, block) {
                chunk = Self.chunk(around: NSUnionRange(chunk, block).clamped(to: text.length), in: text)
                widened = true
            }
        }
        let outside = { (blocks: [NSRange]) in blocks.filter { !Self.touches($0, chunk) }.sorted { $0.location < $1.location } }
        guard outside(fences + comments) == outside(shifted) else { return apply(to: textView) }

        apply(to: textView, range: chunk, fenced: fences, comments: comments)
        textView.surfaceClearCheckingMarksInCode(in: chunk)
        lastPassWasFull = false
    }

    /// The paragraphs around `range` out to the nearest blank lines, one
    /// paragraph further each way first: an edit that blanks a line splits
    /// a chunk and one that fills a blank line joins two, and the
    /// neighbours restyle either way. The bounding blank lines are included.
    static func chunk(around range: NSRange, in text: NSString) -> NSRange {
        guard text.length > 0 else { return NSRange(location: 0, length: 0) }
        var chunk = text.paragraphRange(for: range)
        if chunk.location > 0 {
            chunk = NSUnionRange(chunk, text.paragraphRange(for: NSRange(location: chunk.location - 1, length: 0)))
        }
        if NSMaxRange(chunk) < text.length {
            chunk = NSUnionRange(chunk, text.paragraphRange(for: NSRange(location: NSMaxRange(chunk), length: 0)))
        }
        while chunk.location > 0, !isBlank(text.paragraphRange(for: NSRange(location: chunk.location, length: 0)), in: text) {
            chunk = NSUnionRange(chunk, text.paragraphRange(for: NSRange(location: chunk.location - 1, length: 0)))
        }
        while NSMaxRange(chunk) < text.length, !isBlank(text.paragraphRange(for: NSRange(location: NSMaxRange(chunk) - 1, length: 0)), in: text) {
            chunk = NSUnionRange(chunk, text.paragraphRange(for: NSRange(location: NSMaxRange(chunk), length: 0)))
        }
        return chunk
    }

    private static func isBlank(_ paragraph: NSRange, in text: NSString) -> Bool {
        text.substring(with: paragraph).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private static func touches(_ a: NSRange, _ b: NSRange) -> Bool {
        a.location < NSMaxRange(b) && b.location < NSMaxRange(a)
    }

    private static func contains(_ outer: NSRange, _ inner: NSRange) -> Bool {
        inner.location >= outer.location && NSMaxRange(inner) <= NSMaxRange(outer)
    }

    private func apply(to textView: some StyledSurface, range: NSRange, fenced: [NSRange], comments: [NSRange]) {
        guard let storage = textView.surfaceStorage else { return }
        pendingEdit = nil
        pendingIsCompound = false
        styledFences = fenced
        styledComments = comments

        let source = storage.string
        let selection = textView.surfaceSelection
        var hadImages = false
        if range.length > 0 {
            storage.enumerateAttribute(.imageSource, in: range) { value, _, stop in
                guard value != nil else { return }
                hadImages = true
                stop.pointee = true
            }
        }

        storage.beginEditing()
        storage.setAttributes(Self.baseAttributes, range: range)
        applyThematicBreaks(to: storage, source: source, range: range)
        applyHeadings(to: storage, source: source, range: range)
        applyBlockQuotes(to: storage, source: source, range: range)
        // Code spans go first among the inline styles: the passes below
        // skip anything already set in the code font, so span content
        // stays literal.
        applyInlineCode(to: storage, source: source, range: range)
        // Inline math is set in the code font straight after, for the same
        // reason: `a_1 * b_2` is LaTeX, not emphasis. Its rendering is set
        // later, once lists and quotes have settled the paragraph styles.
        // With math off, dollars are prose and a `math` fence is code.
        let math = Appearance.mathEnabled
        let displayMath = math ? Self.mathBlocks(in: source, range: range, fenced: fenced, comments: comments) : []
        let inlineMath = math ? Self.inlineMathSpans(
            in: source, range: range,
            excluding: fenced + comments + displayMath.map(\.range)
        ) : []
        markInlineMath(inlineMath, in: storage)
        applyDelimitedStyle(
            Self.strongEmphasisPattern,
            trait: [.bold, .italic],
            to: storage,
            source: source,
            range: range
        )
        applyDelimitedStyle(
            Self.strongPattern,
            trait: .bold,
            to: storage,
            source: source,
            range: range
        )
        applyDelimitedStyle(
            Self.emphasisPattern,
            trait: .italic,
            to: storage,
            source: source,
            range: range
        )
        applyDelimitedStyle(
            Self.underscoreStrongPattern,
            trait: .bold,
            to: storage,
            source: source,
            range: range
        )
        applyDelimitedStyle(
            Self.underscoreEmphasisPattern,
            trait: .italic,
            to: storage,
            source: source,
            range: range
        )
        applyUnderline(to: storage, source: source, range: range)
        applyStrikethrough(to: storage, source: source, range: range)
        applyHighlights(to: storage, source: source, range: range)
        applyLinks(to: storage, source: source, range: range)
        applyArrows(to: storage, source: source, range: range)
        let imageURLs = applyBlockImages(
            to: storage, source: source, range: range,
            documentURL: textView.surfaceDocumentURL,
            width: Self.measure(of: textView),
            excluding: fenced + comments
        )
        applyListMarkers(to: storage, source: source, range: range)
        applyInlineMath(inlineMath, to: storage, source: source, width: Self.measure(of: textView))
        applyCodeBlocks(to: storage, source: source, range: range, fenced: fenced)
        applyDisplayMath(displayMath, to: storage, source: source, range: range, width: Self.measure(of: textView))
        applyComments(to: storage, source: source, range: range, comments: comments)
        applyPageBreaks(
            to: storage, source: source, range: range, comments: comments,
            printing: textView.surfaceIsPrinting
        )
        // Tables go last: a cell draws with the styling the passes above
        // gave its source.
        applyTables(
            to: storage, source: source, range: range,
            excluding: fenced + comments + displayMath.map(\.range),
            width: Self.measure(of: textView)
        )
        // Concealed characters stay in the layout as zero-advance control
        // glyphs; a kern (the letter spacing) on them would still widen the
        // line off the active paragraph, so they carry none.
        storage.enumerateAttribute(.concealable, in: range) { value, range, _ in
            guard value != nil else { return }
            storage.addAttribute(.kern, value: 0, range: range)
        }
        storage.endEditing()

        textView.surfaceTypingAttributes = Self.baseAttributes
        textView.surfaceSelection = selection
        // The watchers want every image the text shows, which is the set
        // carrying `.imageSource`; a chunk that neither had nor has one
        // leaves them alone.
        guard hadImages || !imageURLs.isEmpty else { return }
        var watched = imageURLs
        storage.enumerateAttribute(.imageSource, in: NSRange(location: 0, length: storage.length)) { value, _, _ in
            if let url = value as? URL { watched.insert(url) }
        }
        textView.surfaceWatchImages(watched)
    }

    /// `---`, `***`, or `___` alone on a line is a thematic break: the
    /// source conceals off the active paragraph and a hairline rule draws
    /// across the measure instead. Inside a code fence the later code pass
    /// resets the line, so fenced runes stay literal.
    private static let thematicBreakPattern = try! NSRegularExpression(
        pattern: #"(?m)^(?:-{3,}|\*{3,}|_{3,})[\t ]*$"#
    )

    private func applyThematicBreaks(
        to storage: NSTextStorage,
        source: String,
        range: NSRange
    ) {
        Self.thematicBreakPattern.enumerateMatches(in: source, range: range) { match, _, _ in
            guard let match else { return }
            storage.addAttribute(.foregroundColor, value: Appearance.mutedInk, range: match.range)
            storage.addAttribute(.concealable, value: true, range: match.range)
            storage.addAttribute(.thematicBreak, value: true, range: match.range)
        }
    }

    private func applyHeadings(
        to storage: NSTextStorage,
        source: String,
        range: NSRange
    ) {
        Self.headingPattern.enumerateMatches(in: source, range: range) { match, _, _ in
            guard let match else { return }

            let markerRange = match.range(at: 1)
            let contentRange = match.range(at: 2)
            let size = Appearance.headingSize(level: markerRange.length)

            storage.addAttribute(.foregroundColor, value: Appearance.mutedInk, range: markerRange)
            storage.addAttribute(.font, value: Appearance.headingFont(size: size), range: contentRange)
            // The marker and the whitespace up to the content vanish together
            // when the selection leaves the paragraph, so the heading text sits
            // on the margin.
            storage.addAttribute(
                .concealable,
                value: true,
                range: NSRange(location: markerRange.location, length: contentRange.location - markerRange.location)
            )
        }
    }

    /// Adds a symbolic trait to whatever font already covers the content so
    /// bold and italic compose with each other and with block-quote italics.
    private func applyDelimitedStyle(
        _ pattern: NSRegularExpression,
        trait: NSFontDescriptor.SymbolicTraits,
        to storage: NSTextStorage,
        source: String,
        range: NSRange
    ) {
        pattern.enumerateMatches(in: source, range: range) { match, _, _ in
            guard let match, !Self.isCode(at: match.range.location, in: storage) else { return }
            let contentRange = (1..<match.numberOfRanges)
                .map { match.range(at: $0) }
                .first { $0.location != NSNotFound } ?? match.range

            storage.enumerateAttribute(.font, in: contentRange) { value, fontRange, _ in
                let current = (value as? NSFont) ?? Appearance.bodyFont()
                let traits = current.fontDescriptor.symbolicTraits.union(trait)
                #if os(macOS)
                let descriptor = current.fontDescriptor.withSymbolicTraits(traits)
                let font = NSFont(descriptor: descriptor, size: current.pointSize) ?? current
                #else
                let descriptor = current.fontDescriptor.withSymbolicTraits(traits) ?? current.fontDescriptor
                let font = UIFont(descriptor: descriptor, size: current.pointSize)
                #endif
                storage.addAttribute(.font, value: font, range: fontRange)
            }
            dimDelimiters(around: contentRange, in: match.range, storage: storage)
        }
    }

    private func applyInlineCode(
        to storage: NSTextStorage,
        source: String,
        range: NSRange
    ) {
        let text = source as NSString
        Self.codePattern.enumerateMatches(in: source, range: range) { match, _, _ in
            guard let match else { return }

            var contentRange = match.range(at: 2)
            // One space each side is part of the delimiters when both are
            // present (how `` ` `` carries a backtick), so it hides with
            // them and stays outside the chip.
            if contentRange.length > 2,
               text.character(at: contentRange.location) == 0x20,
               text.character(at: NSMaxRange(contentRange) - 1) == 0x20 {
                contentRange = NSRange(location: contentRange.location + 1, length: contentRange.length - 2)
            }
            storage.addAttribute(
                .font,
                value: Appearance.codeFont(),
                range: contentRange
            )
            // The band colour marks the span as a chip: the layout manager
            // recognises it in `fillBackgroundRectArray` and rounds it.
            storage.addAttribute(.backgroundColor, value: Appearance.codeBlockBackground, range: contentRange)
            dimDelimiters(around: contentRange, in: match.range, storage: storage)
        }
    }

    /// The room an ordered `marker` leaves short of the widest common marker
    /// of its kind (`III.`, `iii.`, `9.`, `D.`, `d.`), so siblings' text
    /// aligns. Wider markers take their own width. Unordered markers and
    /// task items pad nothing.
    static func markerColumnPad(for marker: String) -> CGFloat {
        guard !["-", "*", "+"].contains(marker), let delimiter = marker.last else { return 0 }
        let body = marker.dropLast()
        let reference: String
        if body.first?.isNumber == true {
            reference = body.last?.isLetter == true ? "9b" : "9"
        } else if body.count > 1 || ["i", "I"].contains(body) {
            reference = body.first!.isUppercase ? "III" : "iii"
        } else {
            reference = body.first!.isUppercase ? "D" : "d"
        }
        let font = Appearance.bodyFont()
        let width = { (text: String) in (text as NSString).size(withAttributes: [.font: font]).width }
        return max(0, width(reference + String(delimiter)) - width(marker))
    }

    /// The first-line indent for a list item whose match starts at
    /// `location`: the base list indent plus a full nesting step per two
    /// leading spaces (or a tab), less the width those characters already
    /// take when rendered — so the marker lands on the step and the layout
    /// never depends on which paragraph is active.
    private static func nestedIndent(at location: Int, in source: String) -> CGFloat {
        let text = source as NSString
        var index = location
        var level = 0
        var spaces = 0
        var whitespace = ""
        while index < text.length {
            switch text.character(at: index) {
            case 0x09: level += 1; whitespace += "\t"
            case 0x20: spaces += 1; whitespace += " "
            default: index = text.length; continue
            }
            index += 1
        }
        level += spaces / 2
        guard level > 0 else { return Appearance.listIndent }
        let width = (whitespace as NSString).size(withAttributes: [.font: Appearance.bodyFont()]).width
        var indent = max(
            Appearance.listIndent,
            Appearance.listIndent + CGFloat(level) * Appearance.listNestIndent - width
        )
        // Under an ordered parent a nested item's text sits at least a
        // marker gap right of the parent's text, so nesting reads even when
        // the parent's marker column is wide; otherwise the plain step holds.
        if let parentText = orderedParentTextStart(before: location, leading: whitespace, in: source),
           let match = listMarkerPattern.firstMatch(in: source, range: text.paragraphRange(for: NSRange(location: location, length: 0))),
           match.range.location == location, match.range(at: 3).location == NSNotFound {
            let marker = text.substring(with: match.range(at: 1))
            let pad = markerColumnPad(for: marker)
            let ownText = Appearance.listMarkerGap + pad
                + (text.substring(with: match.range) as NSString).size(withAttributes: [.font: Appearance.bodyFont()]).width
            indent = max(indent, parentText + Appearance.listMarkerGap - ownText)
        }
        return indent
    }

    /// Where the text of the ordered list item that parents the line at
    /// `location` starts, or nil when the parent is a bullet, a task, or
    /// missing. The parent is the nearest item above with less leading
    /// whitespace than `leading`.
    private static func orderedParentTextStart(before location: Int, leading: String, in source: String) -> CGFloat? {
        let text = source as NSString
        let ownWidth = leading.reduce(0) { $0 + ($1 == "\t" ? 2 : 1) }
        var cursor = text.paragraphRange(for: NSRange(location: location, length: 0)).location
        while cursor > 0 {
            let line = text.paragraphRange(for: NSRange(location: cursor - 1, length: 0))
            cursor = line.location
            guard let match = listMarkerPattern.firstMatch(in: source, range: line),
                  match.range.location == line.location else { continue }
            let markerRange = match.range(at: 1)
            let lead = text.substring(with: NSRange(location: line.location, length: markerRange.location - line.location))
            guard lead.allSatisfy({ $0 == " " || $0 == "\t" }) else { return nil }
            let width = lead.reduce(0) { $0 + ($1 == "\t" ? 2 : 1) }
            guard width < ownWidth else { continue }
            let marker = text.substring(with: markerRange)
            guard renderedListMarker(for: marker) == nil, match.range(at: 3).location == NSNotFound else { return nil }
            let prefix = text.substring(with: match.range)
            return nestedIndent(at: line.location, in: source) + Appearance.listMarkerGap + markerColumnPad(for: marker)
                + (prefix as NSString).size(withAttributes: [.font: Appearance.bodyFont()]).width
        }
        return nil
    }

    private func applyListMarkers(
        to storage: NSTextStorage,
        source: String,
        range: NSRange
    ) {
        Self.listMarkerPattern.enumerateMatches(in: source, range: range) { match, _, _ in
            guard let match else { return }
            let markerRange = match.range(at: 1)
            let prefix = (source as NSString).substring(with: match.range)
            let marker = (source as NSString).substring(with: markerRange)
            storage.addAttribute(.foregroundColor, value: Appearance.mutedInk, range: markerRange)
            // Kerning after the marker's last character widens the gap to
            // the text without a source change; the hanging indent accounts
            // for it below. Kern is per glyph, so an ordered marker like
            // `1.` gets it only after the period, not between its glyphs.
            // An ordered marker pads to its kind's column, so the text of
            // `II.` and `III.` (or `9.` and `10.`) starts at one x.
            let pad = match.range(at: 3).location == NSNotFound ? Self.markerColumnPad(for: marker) : 0
            storage.addAttribute(
                .kern, value: Appearance.letterSpacing + Appearance.listMarkerGap + pad,
                range: NSRange(location: NSMaxRange(markerRange) - 1, length: 1)
            )

            var rendered = Array(prefix)
            var boxWidth: CGFloat = 0
            let boxRange = match.range(at: 3)
            if boxRange.location != NSNotFound {
                // A task item: a circle the text view draws stands in for
                // the marker. The marker, the gap, and the box's characters
                // conceal, except the `[`, which reserves the circle's
                // width and the marker gap; the hanging indent reserves the
                // same room, so the layout is stable. Unlike other
                // concealment this holds on the active paragraph too, and
                // the prefix is one unit for the caret (`ListPrefix`).
                let box = (source as NSString).substring(with: boxRange)
                let prefixRange = NSRange(location: markerRange.location, length: NSMaxRange(boxRange) - markerRange.location)
                let circle = NSRange(location: boxRange.location, length: 1)
                storage.addAttribute(.concealable, value: true, range: prefixRange)
                storage.removeAttribute(.concealable, range: circle)
                storage.addAttribute(.reservedWidth, value: Self.taskBoxReservedWidth, range: circle)
                storage.addAttribute(.foregroundColor, value: Appearance.mutedInk, range: prefixRange)
                storage.addAttribute(.taskBox, value: box, range: prefixRange)
                #if os(macOS)
                storage.addAttribute(.cursor, value: NSCursor.pointingHand, range: prefixRange)
                #endif
                boxWidth = Self.taskBoxReservedWidth
                let indentLength = markerRange.location - match.range.location
                rendered = Array(prefix.prefix(indentLength))
                    + Array(prefix.dropFirst(NSMaxRange(boxRange) - match.range.location))
            } else {
                // A plain item: the marker renders as its symbol on every
                // paragraph, the active one included, and with its gap is
                // one unit for the caret (`ListPrefix`), so entering the
                // item never reflows it.
                storage.addAttribute(.listMarker, value: true, range: markerRange)
                if let symbol = Self.renderedListMarker(for: marker) {
                    storage.addAttribute(.glyphSubstitute, value: symbol, range: markerRange)
                    storage.addAttribute(.font, value: Appearance.markerFont(for: symbol), range: markerRange)
                    // The prefix is ASCII, so UTF-16 and Character offsets agree.
                    rendered[markerRange.location - match.range.location] = Character(symbol)
                }
            }
            // Wrapped lines hang under the item's text, measured from the
            // prefix as it renders. Quote lines keep their own style, which
            // already hangs under the quote marker.
            let paragraphRange = (source as NSString).paragraphRange(for: match.range)
            if storage.attribute(.blockQuote, at: match.range.location, effectiveRange: nil) == nil {
                // Non-blank lines that follow without a marker of their own
                // are lazy continuations of the item (a hard-wrapped item);
                // they align under the item's text with no spacing between.
                let continuations = Self.continuationParagraphs(after: paragraphRange, in: source, limit: NSMaxRange(range))
                if boxRange.location != NSNotFound, (source as NSString).substring(with: boxRange) != "[ ]" {
                    // A done item's text recedes into the quote ink, with no
                    // strikethrough, so the source still reads as prose.
                    // Delimiters, links, and code keep their own inks.
                    for paragraph in [paragraphRange] + continuations {
                        let text = NSRange(
                            location: max(paragraph.location, NSMaxRange(match.range)),
                            length: NSMaxRange(paragraph) - max(paragraph.location, NSMaxRange(match.range))
                        )
                        guard text.length > 0 else { continue }
                        storage.enumerateAttribute(.foregroundColor, in: text) { value, run, _ in
                            guard value as? NSColor == Appearance.ink else { return }
                            storage.addAttribute(.foregroundColor, value: Appearance.quoteInk, range: run)
                        }
                    }
                }
                let itemStyle = Appearance.hangingParagraphStyle(
                    under: String(rendered),
                    indent: Self.nestedIndent(at: match.range.location, in: source),
                    gap: boxWidth > 0 ? boxWidth : Appearance.listMarkerGap + pad,
                    spacing: continuations.isEmpty ? nil : 0
                )
                storage.addAttribute(.paragraphStyle, value: itemStyle, range: paragraphRange)
                for (index, continuation) in continuations.enumerated() {
                    storage.addAttribute(
                        .paragraphStyle,
                        value: Appearance.flushParagraphStyle(
                            indent: itemStyle.headIndent, spacing: index == continuations.count - 1 ? nil : 0
                        ),
                        range: continuation
                    )
                    // Source that hard-wraps under the marker indents the
                    // continuation with spaces; the paragraph already sits
                    // under the text, so that whitespace is concealed rather
                    // than rendered on top. It stays concealed on the active
                    // paragraph too: revealing it would shift the line
                    // sideways under the caret with nothing new to see.
                    let leading = Self.leadingWhitespace(of: continuation, in: source)
                    if leading.length > 0 {
                        storage.addAttribute(.concealable, value: true, range: leading)
                        storage.addAttribute(.pinned, value: true, range: leading)
                    }
                }
            }
        }
    }

    /// Fenced source is literal, so this pass runs last and starts the
    /// block's attributes over: emphasis, lists, links, and arrows styled
    /// by the passes above are cleared, everything is set in the code font,
    /// and the fence lines dim and hide off the active paragraph. The
    /// `.codeBlock` mark lets the text view draw the background band.
    private func applyCodeBlocks(
        to storage: NSTextStorage,
        source: String,
        range: NSRange,
        fenced: [NSRange]
    ) {
        let text = source as NSString
        let math = Appearance.mathEnabled
        for blockRange in fenced where Self.touches(blockRange, range) && !(math && Self.isMathFence(blockRange, in: text)) {
            let block = text.paragraphRange(for: blockRange)

            var attributes = Self.baseAttributes
            attributes[.font] = Appearance.codeFont()
            // No spacing inside the block, so the band is one unbroken
            // panel; the closing fence keeps the ordinary spacing to
            // whatever follows.
            attributes[.paragraphStyle] = Appearance.flushParagraphStyle(
                indent: Appearance.codeBlockInset, spacing: 0
            )
            storage.setAttributes(attributes, range: block)
            let closingLine = text.paragraphRange(for: NSRange(location: NSMaxRange(blockRange) - 1, length: 0))
            storage.addAttribute(
                .paragraphStyle,
                value: Appearance.flushParagraphStyle(indent: Appearance.codeBlockInset),
                range: closingLine
            )
            storage.addAttribute(.codeBlock, value: true, range: block)

            let openingLine = text.paragraphRange(for: NSRange(location: blockRange.location, length: 0))
            for line in [openingLine, closingLine] {
                var fence = line
                while fence.length > 0 {
                    let last = text.character(at: NSMaxRange(fence) - 1)
                    guard last == 0x0A || last == 0x0D else { break }
                    fence.length -= 1
                }
                guard fence.length > 0 else { continue }
                storage.addAttribute(.foregroundColor, value: Appearance.mutedInk, range: fence)
                // The first fence character draws as an invisible space
                // instead of concealing: a fragment that starts with `.null`
                // glyphs attaches them to the previous fragment, whose
                // paragraph spacing then reads from the fence's spacing-0
                // style — the line above the block would shift on reveal. A
                // real glyph keeps the fence row its own fragment.
                storage.addAttribute(.glyphSubstitute, value: " ", range: NSRange(location: fence.location, length: 1))
                if fence.length > 1 {
                    storage.addAttribute(
                        .concealable, value: true,
                        range: NSRange(location: fence.location + 1, length: fence.length - 1)
                    )
                }
            }
        }
    }

    /// A display-math block draws as its formula, typeset by `MathStore`,
    /// in a band its closing line's paragraph spacing reserves, as a block
    /// image does. The band is there whether the block is revealed or not,
    /// so the caret entering it moves nothing: off the active paragraph the
    /// source conceals and the formula centres on the block and its band
    /// together; on it the source shows and the formula previews in the
    /// band below. Source that does not parse is never concealed, and its
    /// band carries the error. Runs after the code pass, over whatever the
    /// passes before it set, as that pass does for code.
    private func applyDisplayMath(
        _ blocks: [(range: NSRange, latex: String)],
        to storage: NSTextStorage,
        source: String,
        range: NSRange,
        width: CGFloat
    ) {
        let text = source as NSString
        for block in blocks where Self.touches(block.range, range) {
            let paragraphs = text.paragraphRange(for: block.range)
            var attributes = Self.baseAttributes
            attributes[.font] = Appearance.codeFont()
            attributes[.foregroundColor] = Appearance.mutedInk
            attributes[.paragraphStyle] = Appearance.paragraphStyle(spacing: 0)
            storage.setAttributes(attributes, range: paragraphs)
            storage.addAttribute(.mathSource, value: MathBlock(latex: block.latex), range: paragraphs)

            let closingLine = text.paragraphRange(for: NSRange(location: NSMaxRange(block.range) - 1, length: 0))
            let band = MathStore.shared.bandHeight(for: block.latex, width: width)
            storage.addAttribute(
                .paragraphStyle,
                value: Appearance.paragraphStyle(spacing: band + Appearance.paragraphSpacing),
                range: closingLine
            )
            guard case .success = MathStore.shared.display(block.latex) else { continue }

            var location = paragraphs.location
            while location < NSMaxRange(paragraphs) {
                var line = text.paragraphRange(for: NSRange(location: location, length: 0))
                location = NSMaxRange(line)
                while line.length > 0 {
                    let last = text.character(at: NSMaxRange(line) - 1)
                    guard last == 0x0A || last == 0x0D else { break }
                    line.length -= 1
                }
                guard line.length > 0 else { continue }
                // As with a fence, the first character draws as an
                // invisible space so each row keeps its own fragment.
                storage.addAttribute(.glyphSubstitute, value: " ", range: NSRange(location: line.location, length: 1))
                if line.length > 1 {
                    storage.addAttribute(
                        .concealable, value: true,
                        range: NSRange(location: line.location + 1, length: line.length - 1)
                    )
                }
            }
        }
    }

    /// The inline formulas in `range`, `$` to `$`, with their LaTeX, in
    /// document order. Code spans win: a formula overlapping one is left
    /// as typed, as is one inside an `excluding` range (fences, comments,
    /// display blocks).
    static func inlineMathSpans(
        in source: String,
        range: NSRange,
        excluding: [NSRange]
    ) -> [(range: NSRange, latex: String)] {
        let text = source as NSString
        var code: [NSRange] = []
        codePattern.enumerateMatches(in: source, range: range) { match, _, _ in
            if let match { code.append(match.range) }
        }
        var spans: [(range: NSRange, latex: String)] = []
        inlineMathPattern.enumerateMatches(in: source, range: range) { match, _, _ in
            guard let match, !(code + excluding).contains(where: { touches($0, match.range) }) else { return }
            spans.append((match.range, text.substring(with: match.range(at: 1))))
        }
        return spans
    }

    /// Sets each formula's source in the code font, muted, so the inline
    /// passes that follow skip it as they skip a code span.
    private func markInlineMath(_ spans: [(range: NSRange, latex: String)], in storage: NSTextStorage) {
        for span in spans {
            storage.addAttribute(.font, value: Appearance.codeFont(), range: span.range)
            storage.addAttribute(.foregroundColor, value: Appearance.mutedInk, range: span.range)
        }
    }

    /// An inline formula draws in the line, typeset by `MathStore` at the
    /// size that matches the text around it: off the active paragraph its
    /// source conceals and its first `$` reserves the formula's width,
    /// where the text view draws it on the baseline; on it the source
    /// shows, as a link's destination does. Source that does not parse
    /// stays visible, with the error as its tooltip. A paragraph holding a
    /// formula taller than its lines gets lines tall enough for it in both
    /// states, so the caret entering it never changes its height.
    private func applyInlineMath(
        _ spans: [(range: NSRange, latex: String)],
        to storage: NSTextStorage,
        source: String,
        width: CGFloat
    ) {
        let text = source as NSString
        var extents: [NSRange: (ascent: CGFloat, descent: CGFloat)] = [:]
        for span in spans {
            let paragraph = text.paragraphRange(for: span.range)
            // The text beside the formula sets its size and ink: the
            // character after it on the line, or else the one before.
            var neighbour: Int?
            let after = NSMaxRange(span.range)
            if after < NSMaxRange(paragraph), ![0x0A, 0x0D].contains(text.character(at: after)) {
                neighbour = after
            } else if span.range.location > paragraph.location {
                neighbour = span.range.location - 1
            }
            var font = Appearance.bodyFont()
            var color = Appearance.mathInk
            if let neighbour {
                if let near = storage.attribute(.font, at: neighbour, effectiveRange: nil) as? NSFont,
                   near != Appearance.codeFont() {
                    font = near
                }
                if storage.attribute(.foregroundColor, at: neighbour, effectiveRange: nil) as? NSColor == Appearance.quoteInk {
                    color = Appearance.quoteInk
                }
            }
            let size = Appearance.inlineMathSize(for: font)

            // Emphasis around the formula may have added a trait to the
            // code font; the source reads the same either way.
            storage.addAttribute(.font, value: Appearance.codeFont(), range: span.range)
            storage.addAttribute(.foregroundColor, value: Appearance.mutedInk, range: span.range)
            storage.addAttribute(.inlineMath, value: InlineMath(latex: span.latex, size: size, color: color), range: span.range)
            switch MathStore.shared.typeset(span.latex, style: .inline, size: size) {
            case .success(let formula):
                let fitted = formula.fitted(to: width)
                let scale = formula.width > 0 ? fitted.width / formula.width : 1
                storage.addAttribute(.concealable, value: true, range: span.range)
                storage.addAttribute(.reservedWidth, value: fitted.width, range: NSRange(location: span.range.location, length: 1))
                let extent = extents[paragraph] ?? (0, 0)
                extents[paragraph] = (max(extent.ascent, formula.ascent * scale), max(extent.descent, formula.descent * scale))
            case .failure(let failure):
                #if os(macOS)
                storage.addAttribute(.toolTip, value: failure.message, range: span.range)
                #endif
            }
        }

        for (paragraph, extent) in extents {
            // The tallest face on the paragraph sets its ordinary line; the
            // code font of the formula's source is never the tallest.
            var font = Appearance.bodyFont()
            storage.enumerateAttribute(.font, in: paragraph) { value, _, _ in
                if let near = value as? NSFont, near.ascender - near.descender > font.ascender - font.descender { font = near }
            }
            let current = storage.attribute(.paragraphStyle, at: paragraph.location, effectiveRange: nil) as? NSParagraphStyle
                ?? Appearance.paragraphStyle()
            guard let style = current.mutableCopy() as? NSMutableParagraphStyle else { continue }
            // TextKit puts a line's extra height above its glyphs, so the
            // room above the baseline is the line less the face's descent,
            // and a formula's descent overhangs into the leading above the
            // next line. Lines at least as tall as the face's ordinary line
            // also keep a line holding nothing but a formula (whose
            // concealed source is in the smaller code font) from shrinking.
            let multiple = style.lineHeightMultiple > 0 ? style.lineHeightMultiple : 1
            let ordinary = layoutManagerLineHeight(for: font) * multiple
            let needed = max(extent.ascent - font.descender, extent.descent + font.ascender) + Appearance.inlineMathClearance
            style.minimumLineHeight = max(style.minimumLineHeight, ordinary, needed.rounded(.up))
            storage.addAttribute(.paragraphStyle, value: style, range: paragraph)
        }
    }

    /// The height TextKit gives a line set in `font` alone.
    private func layoutManagerLineHeight(for font: NSFont) -> CGFloat {
        Self.measuringLayoutManager.defaultLineHeight(for: font)
    }

    private static let measuringLayoutManager = NSLayoutManager()

    /// The display-math blocks touching `range`, in document order, each
    /// with its LaTeX: fences whose info string is `math`, and `$$` blocks
    /// outside fences and comments. A `$$` block opens on a line starting
    /// with `$$` (indented three spaces at most) and closes on the first
    /// line ending with `$$`, the same line or a later one; a blank line
    /// first means no block, so a half-typed `$$` never swallows what
    /// follows, and a block never spans the blank lines that bound a
    /// restyle chunk.
    static func mathBlocks(
        in source: String,
        range: NSRange,
        fenced: [NSRange],
        comments: [NSRange]
    ) -> [(range: NSRange, latex: String)] {
        let text = source as NSString
        var blocks: [(range: NSRange, latex: String)] = fenced
            .filter { touches($0, range) && isMathFence($0, in: text) }
            .map { block in
                let opening = text.paragraphRange(for: NSRange(location: block.location, length: 0))
                let closing = text.paragraphRange(for: NSRange(location: NSMaxRange(block) - 1, length: 0))
                let body = NSRange(location: NSMaxRange(opening), length: max(0, closing.location - NSMaxRange(opening)))
                return (block, text.substring(with: body))
            }

        var open: (start: Int, latex: String)?
        var location = range.location
        while location < NSMaxRange(range) {
            let paragraph = text.paragraphRange(for: NSRange(location: location, length: 0))
            location = NSMaxRange(paragraph)
            guard !(fenced + comments).contains(where: { NSLocationInRange(paragraph.location, $0) }) else {
                open = nil
                continue
            }
            let raw = text.substring(with: paragraph)
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            var end = NSMaxRange(paragraph)
            while end > paragraph.location, [0x0A, 0x0D].contains(text.character(at: end - 1)) { end -= 1 }

            if let opened = open {
                if line.isEmpty {
                    open = nil
                } else if line.hasSuffix("$$") {
                    blocks.append((
                        NSRange(location: opened.start, length: end - opened.start),
                        opened.latex + "\n" + line.dropLast(2)
                    ))
                    open = nil
                } else {
                    open = (opened.start, opened.latex + "\n" + line)
                }
                continue
            }
            guard raw.prefix(while: { $0 == " " }).count <= 3, line.hasPrefix("$$") else { continue }
            let rest = line.dropFirst(2)
            if rest.count >= 2, rest.hasSuffix("$$") {
                let latex = String(rest.dropLast(2))
                guard !latex.trimmingCharacters(in: .whitespaces).isEmpty else { continue }
                blocks.append((NSRange(location: paragraph.location, length: end - paragraph.location), latex))
            } else {
                open = (paragraph.location, String(rest))
            }
        }
        return blocks.sorted { $0.range.location < $1.range.location }
    }

    /// Whether a fenced block's info string names math (` ```math `).
    static func isMathFence(_ block: NSRange, in text: NSString) -> Bool {
        let opening = text.paragraphRange(for: NSRange(location: block.location, length: 0))
        guard let match = fenceLinePattern.firstMatch(in: text as String, range: opening) else { return false }
        let info = text.substring(with: match.range(at: 2)).trimmingCharacters(in: .whitespacesAndNewlines)
        return info.split(separator: " ").first?.lowercased() == "math"
    }

    private func applyBlockQuotes(
        to storage: NSTextStorage,
        source: String,
        range: NSRange
    ) {
        Self.blockQuotePattern.enumerateMatches(in: source, range: range) { match, _, _ in
            guard let match else { return }
            let markerRange = match.range(at: 1)
            let contentRange = match.range(at: 2)

            storage.addAttribute(.foregroundColor, value: Appearance.mutedInk, range: markerRange)
            // The whole marker group (`>`, nested `> >`, and their spaces)
            // hides off the active paragraph; the margin rule is the cue.
            storage.addAttribute(.concealable, value: true, range: markerRange)
            if contentRange.length > 0 {
                storage.addAttribute(.font, value: Appearance.italicFont(), range: contentRange)
                storage.addAttribute(.foregroundColor, value: Appearance.quoteInk, range: contentRange)
            }
            // Quote text is inset so the rule stands on the text margin.
            // Consecutive quote lines (a hard-wrapped quote) keep only line
            // spacing between them so they read as one block under one rule.
            let paragraphRange = (source as NSString).paragraphRange(for: match.range)
            let next = NSMaxRange(paragraphRange)
            let continues = next < NSMaxRange(range)
                && Self.blockQuotePattern.firstMatch(in: source, range: NSRange(location: next, length: NSMaxRange(range) - next))?.range.location == next
            storage.addAttribute(
                .paragraphStyle,
                value: Appearance.flushParagraphStyle(indent: Appearance.quoteIndent, spacing: continues ? 0 : nil),
                range: match.range
            )
            // Include the trailing newline so consecutive quote lines form one
            // run and draw a single unbroken rule.
            storage.addAttribute(.blockQuote, value: true, range: paragraphRange)
        }
    }

    /// Paragraph ranges following `paragraphRange` that continue a list item:
    /// non-blank and not starting a list item, heading, or block quote.
    private static func continuationParagraphs(after paragraphRange: NSRange, in source: String, limit: Int) -> [NSRange] {
        let text = source as NSString
        var found: [NSRange] = []
        var cursor = NSMaxRange(paragraphRange)
        while cursor < limit {
            let paragraph = text.paragraphRange(for: NSRange(location: cursor, length: 0))
            let line = text.substring(with: paragraph)
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, !startsBlock(line) else { break }
            found.append(paragraph)
            cursor = NSMaxRange(paragraph)
        }
        return found
    }

    private static func leadingWhitespace(of paragraph: NSRange, in source: String) -> NSRange {
        let text = source as NSString
        var end = paragraph.location
        while end < NSMaxRange(paragraph), [0x20, 0x09].contains(text.character(at: end)) { end += 1 }
        return NSRange(location: paragraph.location, length: end - paragraph.location)
    }

    private static func startsBlock(_ line: String) -> Bool {
        let range = NSRange(location: 0, length: line.utf16.count)
        // A block image is its own band, never a hard-wrapped item: the
        // flush style a continuation takes would drop the spacing the
        // image reserved and the text below would run over the picture.
        return [listMarkerPattern, headingPattern, blockQuotePattern, blockImagePattern].contains {
            $0.firstMatch(in: line, range: range)?.range.location == 0
        }
    }

    /// Delimiters are dimmed and, off the active paragraph, concealed; the
    /// styled content between them stays.
    private func applyUnderline(
        to storage: NSTextStorage,
        source: String,
        range: NSRange
    ) {
        Self.underlinePattern.enumerateMatches(in: source, range: range) { match, _, _ in
            guard let match, !Self.isCode(at: match.range.location, in: storage) else { return }
            let contentRange = match.range(at: 1)
            storage.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: contentRange)
            dimDelimiters(around: contentRange, in: match.range, storage: storage)
        }
    }

    /// `~~text~~`: the content is struck through in its own ink; the tildes
    /// are dimmed and, off the active paragraph, concealed.
    private func applyStrikethrough(
        to storage: NSTextStorage,
        source: String,
        range: NSRange
    ) {
        Self.strikethroughPattern.enumerateMatches(in: source, range: range) { match, _, _ in
            guard let match, !Self.isCode(at: match.range.location, in: storage) else { return }
            let contentRange = match.range(at: 1)
            storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: contentRange)
            dimDelimiters(around: contentRange, in: match.range, storage: storage)
        }
    }

    /// `<mark>text</mark>` and `==text==`: a tint of the highlight's color
    /// sits behind the text, which keeps its ink; the markers are dimmed
    /// and, off the active paragraph, concealed. The layout manager knows
    /// the tint and draws it as a rounded band.
    private func applyHighlights(
        to storage: NSTextStorage,
        source: String,
        range: NSRange
    ) {
        for span in Highlight.spans(in: source, range: range) {
            guard !Self.isCode(at: span.range.location, in: storage), !Self.isCode(at: span.content.location, in: storage) else { continue }
            storage.addAttribute(.backgroundColor, value: span.color.tint, range: span.content)
            dimDelimiters(around: span.content, in: span.range, storage: storage)
        }
    }

    private func applyLinks(
        to storage: NSTextStorage,
        source: String,
        range: NSRange
    ) {
        Self.linkPattern.enumerateMatches(in: source, range: range) { match, _, _ in
            guard let match, !Self.isCode(at: match.range.location, in: storage) else { return }
            let textRange = match.range(at: 1)
            let destination = (source as NSString).substring(with: match.range(at: 2))
            storage.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: textRange)
            storage.addAttribute(.linkDestination, value: destination, range: textRange)
            storage.addAttribute(.address, value: true, range: match.range(at: 2))
            #if os(macOS)
            storage.addAttribute(.cursor, value: NSCursor.pointingHand, range: textRange)
            #endif
            // `[` and `](destination)` hide off the active paragraph.
            dimDelimiters(around: textRange, in: match.range, storage: storage)
        }
    }

    /// A pipe table draws as a grid without touching the source. Each row
    /// stays its own paragraph. Off the active paragraph the whole row
    /// conceals to an empty line, the layout manager gives that line the
    /// height the wrapped cells need (`TableRowMark`), and the text view
    /// draws the cells there. On the active paragraph the row shows its
    /// source, pipes included, and keeps at least the same height, so the
    /// rows above never move. The delimiter row collapses to the hairline
    /// under the header. A table in a list item stays as source.
    private func applyTables(
        to storage: NSTextStorage,
        source: String,
        range: NSRange,
        excluding: [NSRange],
        width: CGFloat
    ) {
        let text = source as NSString
        for table in MarkdownTable.tables(in: source, range: range, excluding: excluding) {
            guard Self.listMarkerPattern.firstMatch(in: source, range: table.header.line) == nil else { continue }
            let columns = table.columnCount
            let cells = table.rows.enumerated().map { index, row in
                row.cells.prefix(columns).enumerated().map { column, cell in
                    Self.tableCell(cell, in: storage, text: text, alignment: table.alignments[column], header: index == 0)
                }
            }
            let layout = TableLayout(rows: cells, columnCount: columns, available: width)

            let lines = [table.header, table.delimiter] + table.body
            for (index, row) in lines.enumerated() {
                let paragraph = text.paragraphRange(for: row.line)
                let trailing = index == lines.count - 1 ? Appearance.paragraphSpacing : 0
                let mark: TableRowMark
                switch index {
                case 0:
                    mark = TableRowMark(layout: layout, kind: .header, row: 0, height: layout.rowHeights[0], trailing: trailing)
                case 1:
                    mark = TableRowMark(
                        layout: layout, kind: .delimiter, row: 0,
                        height: Appearance.thematicBreakThickness, trailing: trailing
                    )
                default:
                    mark = TableRowMark(
                        layout: layout, kind: .body, row: index - 1,
                        height: layout.rowHeights[index - 1], trailing: trailing
                    )
                }
                // The source, when it shows, starts where the cells' text
                // did: under the row's padding.
                let style = NSMutableParagraphStyle()
                style.lineHeightMultiple = Appearance.lineHeightMultiple
                style.paragraphSpacingBefore = index == 1 ? 0 : layout.padding
                storage.addAttribute(.paragraphStyle, value: style, range: paragraph)
                storage.addAttribute(.tableRow, value: mark, range: paragraph)
                // The grid draws the cells; nothing else draws over the
                // concealed line.
                storage.removeAttribute(.inlineMath, range: paragraph)
                storage.removeAttribute(.reservedWidth, range: paragraph)
                if index == 1 {
                    storage.addAttribute(.foregroundColor, value: Appearance.mutedInk, range: row.line)
                } else {
                    for pipe in row.pipes {
                        storage.addAttribute(
                            .foregroundColor, value: Appearance.mutedInk,
                            range: NSRange(location: pipe.pipe, length: 1)
                        )
                    }
                }
                // As with a fence, the first character draws as an
                // invisible space so the row keeps its own fragment.
                storage.addAttribute(.glyphSubstitute, value: " ", range: NSRange(location: row.line.location, length: 1))
                if row.line.length > 1 {
                    storage.addAttribute(
                        .concealable, value: true,
                        range: NSRange(location: row.line.location + 1, length: row.line.length - 1)
                    )
                }
            }
        }
    }

    /// The cell as the grid draws it: the styled source without the
    /// characters that conceal, a substituted glyph in place of its source
    /// character, `\|` as a bare pipe, and the header a step heavier.
    /// Inline math keeps its source.
    private static func tableCell(
        _ range: NSRange,
        in storage: NSTextStorage,
        text: NSString,
        alignment: MarkdownTable.Alignment,
        header: Bool
    ) -> TableCell {
        guard range.length > 0 else { return TableCell(text: NSAttributedString(), sourceOffsets: [range.location]) }
        let style = NSMutableParagraphStyle()
        style.minimumLineHeight = Appearance.tableLineHeight
        style.maximumLineHeight = Appearance.tableLineHeight
        style.lineBreakMode = .byWordWrapping
        switch alignment {
        case .left: style.alignment = .left
        case .center: style.alignment = .center
        case .right: style.alignment = .right
        }
        let codeFont = Appearance.codeFont()
        let rendered = NSMutableAttributedString()
        var offsets: [Int] = []
        let carried: [NSAttributedString.Key] = [
            .font, .foregroundColor, .underlineStyle, .underlineColor, .strikethroughStyle, .kern, .linkDestination,
        ]
        storage.enumerateAttributes(in: range) { attributes, run, _ in
            guard attributes[.concealable] == nil || attributes[.inlineMath] != nil else { return }
            var kept: [NSAttributedString.Key: Any] = [.paragraphStyle: style]
            for key in carried {
                if let value = attributes[key] { kept[key] = value }
            }
            if let tint = attributes[.backgroundColor] as? NSColor, HighlightColor.isTint(tint) { kept[.backgroundColor] = tint }
            if header, let font = kept[.font] as? NSFont, font != codeFont {
                let traits = font.fontDescriptor.symbolicTraits
                if !traits.contains(.bold) {
                    kept[.font] = Appearance.tableHeaderFont(size: font.pointSize, italic: traits.contains(.italic))
                }
            }
            let substitute = (attributes[.glyphSubstitute] as? String).map { Array($0.utf16) }
            var units: [unichar] = []
            for index in run.location..<NSMaxRange(run) {
                let character = text.character(at: index)
                if character == 0x5C, index + 1 < NSMaxRange(range), text.character(at: index + 1) == 0x7C { continue }
                for unit in substitute ?? [character] {
                    units.append(unit)
                    offsets.append(index)
                }
            }
            rendered.append(NSAttributedString(string: String(utf16CodeUnits: units, count: units.count), attributes: kept))
        }
        offsets.append(NSMaxRange(range))
        return TableCell(text: rendered, sourceOffsets: offsets)
    }

    /// The width a block image may take: the text container's, less its
    /// padding. A view not yet sized (no window) takes the configured
    /// measure, which is what the container becomes once it has one.
    static func measure(of textView: some StyledSurface) -> CGFloat {
        guard let container = textView.surfaceContainer else { return Appearance.maximumMeasure }
        let width = container.size.width - 2 * container.lineFragmentPadding
        return width > 0 ? width : Appearance.maximumMeasure
    }

    /// A block image whose file loads reserves a band under its line — the
    /// paragraph spacing grows by the image's fitted height — and conceals
    /// its whole source off the active paragraph; the text view draws the
    /// bitmap in the band. The band is reserved whether the line is
    /// concealed or revealed, so the caret entering it moves nothing. A
    /// missing or remote file shows its alt text muted and italic with the
    /// punctuation concealed, the way a link shows its text. Returns every
    /// local file an image referred to, present or not, for the view to watch.
    private func applyBlockImages(
        to storage: NSTextStorage,
        source: String,
        range: NSRange,
        documentURL: URL?,
        width: CGFloat,
        excluding fenced: [NSRange]
    ) -> Set<URL> {
        let text = source as NSString
        var urls: Set<URL> = []
        Self.blockImagePattern.enumerateMatches(in: source, range: range) { match, _, _ in
            guard let match, !Self.isCode(at: match.range.location, in: storage),
                  !fenced.contains(where: { NSLocationInRange(match.range.location, $0) })
            else { return }
            let altRange = match.range(at: 1)
            let destination = text.substring(with: match.range(at: 2))
            storage.addAttribute(.address, value: true, range: match.range(at: 2))
            let syntax = NSRange(location: text.range(of: "![", options: [], range: match.range).location, length: 0)
            let opener = NSRange(location: syntax.location, length: altRange.location - syntax.location)
            let closer = NSRange(location: NSMaxRange(altRange), length: NSMaxRange(match.range) - NSMaxRange(altRange))

            let url = MarkdownResource.localURL(for: destination, relativeTo: documentURL)
            if let url { urls.insert(url) }
            guard let url, let dimensions = ImageStore.shared.dimensions(for: url) else {
                storage.addAttribute(.font, value: Appearance.italicFont(), range: altRange)
                storage.addAttribute(.foregroundColor, value: Appearance.mutedInk, range: altRange)
                for range in [opener, closer] {
                    storage.addAttribute(.foregroundColor, value: Appearance.mutedInk, range: range)
                    storage.addAttribute(.concealable, value: true, range: range)
                }
                return
            }

            let paragraph = text.paragraphRange(for: match.range)
            let size = ImageStore.fit(dimensions.naturalSize, width: width)
            storage.addAttribute(
                .paragraphStyle,
                value: Appearance.paragraphStyle(spacing: size.height + Appearance.paragraphSpacing),
                range: paragraph
            )
            storage.addAttribute(.imageSource, value: url, range: paragraph)
            storage.addAttribute(.foregroundColor, value: Appearance.mutedInk, range: match.range)
            // As with a fence, the first character draws as an invisible
            // space so the line keeps its own fragment; the rest conceals.
            storage.addAttribute(.glyphSubstitute, value: " ", range: NSRange(location: opener.location, length: 1))
            storage.addAttribute(
                .concealable, value: true,
                range: NSRange(location: opener.location + 1, length: NSMaxRange(closer) - opener.location - 1)
            )
        }
        return urls
    }

    /// `->` renders as `→`: the `-` is concealed and the `>` is drawn with
    /// the arrow glyph, so the pair takes one glyph's width off the active
    /// paragraph and reads as typed on it. Code spans keep their source.
    private func applyArrows(
        to storage: NSTextStorage,
        source: String,
        range: NSRange
    ) {
        Self.arrowPattern.enumerateMatches(in: source, range: range) { match, _, _ in
            guard let match, !Self.isCode(at: match.range.location, in: storage) else { return }
            storage.addAttribute(.concealable, value: true, range: NSRange(location: match.range.location, length: 1))
            let arrow = NSRange(location: match.range.location + 1, length: 1)
            storage.addAttribute(.glyphSubstitute, value: "→", range: arrow)
            storage.addAttribute(.font, value: Appearance.markerFont(for: "→"), range: arrow)
        }
    }

    /// The ranges of HTML comments outside fenced code, from the source
    /// alone, for the passes that run before the comment pass.
    nonisolated static func commentRanges(in source: String, range: NSRange, fenced: [NSRange]) -> [NSRange] {
        var ranges: [NSRange] = []
        commentPattern.enumerateMatches(in: source, range: range) { match, _, _ in
            guard let match, !fenced.contains(where: { NSLocationInRange(match.range.location, $0) }) else { return }
            ranges.append(match.range)
        }
        return ranges
    }

    /// A comment recedes into the muted ink, delimiters and all, so a
    /// note-to-self or a disabled section reads as one and not as the
    /// document. Nothing inside it is Markdown: earlier passes' styling is
    /// undone, and nothing conceals, so `<!--` and `-->` stay in view.
    /// Comments inside code stay code; this pass runs after the code pass,
    /// so the code font marks them.
    private func applyComments(
        to storage: NSTextStorage,
        source: String,
        range: NSRange,
        comments: [NSRange]
    ) {
        for comment in comments where Self.touches(comment, range) {
            guard !Self.isCode(at: comment.location, in: storage) else { continue }
            for key in [NSAttributedString.Key.concealable, .glyphSubstitute, .underlineStyle, .strikethroughStyle, .linkDestination,
                        .address, .cursor, .imageSource, .thematicBreak, .backgroundColor, .taskBox, .reservedWidth, .listMarker, .pinned] {
                storage.removeAttribute(key, range: comment)
            }
            storage.addAttribute(.font, value: Appearance.bodyFont(), range: comment)
            storage.addAttribute(.foregroundColor, value: Appearance.mutedInk, range: comment)
        }
    }

    /// `<!-- pagebreak -->`, in either case, as the whole of a comment.
    private static let pageBreakPattern = try! NSRegularExpression(
        pattern: #"\A<!--\s*pagebreak\s*-->\z"#, options: .caseInsensitive
    )

    /// A `<!-- pagebreak -->` comment alone on its line ends the page in
    /// Print and Export as PDF: what follows starts the next one. It is a
    /// comment, so other Markdown readers show nothing, and on screen it
    /// stays in view in the muted ink like any comment. On the print
    /// surface the marker conceals, leaving an empty line at the foot of
    /// the page it ends.
    private func applyPageBreaks(
        to storage: NSTextStorage,
        source: String,
        range: NSRange,
        comments: [NSRange],
        printing: Bool
    ) {
        let text = source as NSString
        for comment in comments where Self.touches(comment, range) {
            guard !Self.isCode(at: comment.location, in: storage) else { continue }
            let body = text.substring(with: comment)
            guard Self.pageBreakPattern.firstMatch(in: body, range: NSRange(location: 0, length: (body as NSString).length)) != nil,
                  text.substring(with: text.lineRange(for: comment)).trimmingCharacters(in: .whitespacesAndNewlines) == body
            else { continue }
            storage.addAttribute(.pageBreak, value: true, range: comment)
            if printing {
                storage.addAttribute(.concealable, value: true, range: comment)
            }
        }
    }

    /// The ranges of fenced code blocks, from the first character of the
    /// opening fence to the last of the closing one. The block-image pass
    /// runs before the code pass (which resets whole lines), so `isCode`
    /// cannot see the code font yet; an image-looking line inside a fence
    /// renders literal but must also not resolve, decode, or watch the file
    /// it names.
    ///
    /// Fences pair as CommonMark says, with one departure for the person
    /// typing: a fence line of the opener's character, at least as long,
    /// that carries an info string opens a new block rather than sitting as
    /// content, and the fence that was open is left unclosed, which makes it
    /// prose. So a bare ``` typed above a real ```sh block stays a literal
    /// line until it gets its own closer, instead of swallowing the
    /// paragraph and the block below into one band (#39). A fence of the
    /// other character, or a shorter one, is content as before, so ~~~
    /// around a ``` example, or four backticks around three, still work.
    /// An unterminated fence is never a block, so a half-typed fence never
    /// swallows the rest of the document.
    nonisolated static func fencedBlocks(in source: String, range: NSRange) -> [NSRange] {
        let text = source as NSString
        var blocks: [NSRange] = []
        var open: (character: unichar, length: Int, start: Int)?
        var location = range.location
        let end = NSMaxRange(range)
        while location < end {
            let paragraph = text.paragraphRange(for: NSRange(location: location, length: 0))
            defer { location = NSMaxRange(paragraph) }
            var line = paragraph
            while line.length > 0 {
                let last = text.character(at: NSMaxRange(line) - 1)
                guard last == 0x0A || last == 0x0D else { break }
                line.length -= 1
            }
            guard let match = fenceLinePattern.firstMatch(in: source, range: line) else { continue }
            let fence = match.range(at: 1)
            let character = text.character(at: fence.location)
            let info = text.substring(with: match.range(at: 2)).trimmingCharacters(in: .whitespaces)
            guard let opener = open else {
                open = (character, fence.length, line.location)
                continue
            }
            guard character == opener.character, fence.length >= opener.length else { continue }
            if info.isEmpty {
                blocks.append(NSRange(location: opener.start, length: NSMaxRange(line) - opener.start))
                open = nil
            } else {
                open = (character, fence.length, line.location)
            }
        }
        return blocks
    }

    /// The GitHub-style slug of a heading: lowercased, punctuation dropped
    /// (hyphens and underscores kept), spaces and tabs as hyphens — so
    /// anchors written for GitHub resolve in Paper.
    static func slug(_ heading: String) -> String {
        var slug = ""
        for character in heading.trimmingCharacters(in: .whitespaces).lowercased() {
            if character.isLetter || character.isNumber || character == "_" || character == "-" {
                slug.append(character)
            } else if character == " " || character == "\t" {
                slug.append("-")
            }
        }
        return slug
    }

    /// The content range of the heading a `#fragment` names, or nil for one
    /// naming no heading. A repeated heading takes `-1`, `-2`… suffixes in
    /// document order, as on GitHub; matching is against the heading text,
    /// whose markdown punctuation the slug drops anyway.
    static func fragmentRange(_ fragment: String, in source: String) -> NSRange? {
        var target = fragment.hasPrefix("#") ? String(fragment.dropFirst()) : fragment
        target = (target.removingPercentEncoding ?? target).lowercased()
        guard !target.isEmpty else { return nil }

        let text = source as NSString
        var counts: [String: Int] = [:]
        var found: NSRange?
        headingPattern.enumerateMatches(in: source, range: NSRange(location: 0, length: text.length)) { match, _, stop in
            guard let match else { return }
            let content = match.range(at: 2)
            let base = Self.slug(text.substring(with: content))
            let seen = counts[base, default: 0]
            counts[base] = seen + 1
            if (seen == 0 ? base : "\(base)-\(seen)") == target {
                found = content
                stop.pointee = true
            }
        }
        return found
    }

    /// Whether the character sits inside a code span (the code font is
    /// applied by the first inline pass, so later passes can skip it).
    private static func isCode(at location: Int, in storage: NSTextStorage) -> Bool {
        guard location < storage.length else { return false }
        return storage.attribute(.font, at: location, effectiveRange: nil) as? NSFont == Appearance.codeFont()
    }

    private func dimDelimiters(
        around contentRange: NSRange,
        in matchRange: NSRange,
        storage: NSTextStorage
    ) {
        let prefixLength = contentRange.location - matchRange.location
        let suffixLocation = NSMaxRange(contentRange)
        let suffixLength = NSMaxRange(matchRange) - suffixLocation

        for range in [
            NSRange(location: matchRange.location, length: prefixLength),
            NSRange(location: suffixLocation, length: suffixLength),
        ] {
            storage.addAttribute(.foregroundColor, value: Appearance.mutedInk, range: range)
            storage.addAttribute(.concealable, value: true, range: range)
        }
    }
}

