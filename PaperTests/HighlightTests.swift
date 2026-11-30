import AppKit
import SwiftUI
import Testing
@testable import Paper

/// Highlights are `<mark>` in the source, with the color as a class; the
/// edits that make, recolor and remove them are pure.
struct HighlightEditTests {
    private func apply(_ action: Highlight.Action, to text: String, selection: NSRange) -> (String, NSRange)? {
        guard let edit = Highlight.edit(action, in: text as NSString, selection: selection) else { return nil }
        return ((text as NSString).replacingCharacters(in: edit.range, with: edit.replacement), edit.selection)
    }

    @Test
    func wrapsASelectionAndSelectsTheInnerText() throws {
        let (text, selection) = try #require(apply(.set(.green), to: "mark this done", selection: NSRange(location: 5, length: 4)))
        #expect(text == "mark <mark class=\"green\">this</mark> done")
        #expect((text as NSString).substring(with: selection) == "this")
    }

    @Test
    func yellowIsABareMark() throws {
        let (text, _) = try #require(apply(.set(.yellow), to: "mark this", selection: NSRange(location: 5, length: 4)))
        #expect(text == "mark <mark>this</mark>")
    }

    @Test
    func aCaretTakesTheWordUnderItAndTogglesBack() throws {
        let (text, selection) = try #require(apply(.toggle(.yellow), to: "one two three", selection: NSRange(location: 5, length: 0)))
        #expect(text == "one <mark>two</mark> three")
        let (back, _) = try #require(apply(.toggle(.yellow), to: text, selection: selection))
        #expect(back == "one two three")
    }

    @Test
    func aCaretAnywhereInAHighlightActsOnAllOfIt() throws {
        let source = "a <mark class=\"red\">two words</mark> b"
        let caret = NSRange(location: (source as NSString).range(of: "words").location, length: 0)
        let (recolored, selection) = try #require(apply(.set(.blue), to: source, selection: caret))
        #expect(recolored == "a <mark class=\"blue\">two words</mark> b", "recolors; never nests")
        #expect((recolored as NSString).substring(with: selection) == "two words")
        let (cleared, _) = try #require(apply(.clear, to: source, selection: caret))
        #expect(cleared == "a two words b")
        let inMarker = NSRange(location: 4, length: 0)
        #expect(try #require(apply(.toggle(.yellow), to: source, selection: inMarker)).0 == "a two words b")
    }

    @Test
    func settingTheSameColorIsNoEdit() {
        #expect(apply(.set(.red), to: "<mark class=\"red\">x</mark>", selection: NSRange(location: 18, length: 1)) == nil)
    }

    @Test
    func theEqualsFormIsReadAndRewrittenAsMark() throws {
        let source = "an ==old== note"
        let caret = NSRange(location: 6, length: 0)
        #expect(try #require(apply(.set(.pink), to: source, selection: caret)).0 == "an <mark class=\"pink\">old</mark> note")
        #expect(try #require(apply(.clear, to: source, selection: caret)).0 == "an old note")
    }

    @Test
    func aSelectionAcrossAHighlightsEdgeTakesAllOfItWithoutNesting() throws {
        let source = "one <mark>two</mark> three"
        let start = (source as NSString).range(of: "wo<").location
        let selection = NSRange(location: start, length: (source as NSString).length - start)
        let (text, _) = try #require(apply(.set(.teal), to: source, selection: selection))
        #expect(text == "one <mark class=\"teal\">two three</mark>")
    }

    @Test
    func spaceAtTheEndsStaysOutside() throws {
        let (text, _) = try #require(apply(.set(.yellow), to: "a  word  b", selection: NSRange(location: 1, length: 8)))
        #expect(text == "a  <mark>word</mark>  b")
    }

    @Test
    func aParagraphSelectedWithItsLineEndingIsHighlighted() throws {
        let source = "before\n\n{A brief note—with a dash, etc.}\n\nafter\n"
        let paragraph = (source as NSString).range(of: "{A brief note—with a dash, etc.}\n")
        let (text, _) = try #require(apply(.set(.yellow), to: source, selection: paragraph), "a triple click takes the line ending too")
        #expect(text == "before\n\n<mark>{A brief note—with a dash, etc.}</mark>\n\nafter\n")
        let wider = NSRange(location: paragraph.location - 1, length: paragraph.length + 2)
        #expect(try #require(apply(.set(.yellow), to: source, selection: wider)).0 == text)
    }

    @Test
    func nothingToDoIsNoEdit() {
        #expect(apply(.toggle(.yellow), to: "one  two", selection: NSRange(location: 4, length: 0)) == nil, "no word under the caret")
        #expect(apply(.set(.yellow), to: "one\ntwo", selection: NSRange(location: 0, length: 7)) == nil, "a highlight stays on one line")
        #expect(apply(.clear, to: "plain words", selection: NSRange(location: 0, length: 5)) == nil)
    }

    @Test
    func readsColorsAndFallsBackToYellow() {
        let source = "<mark>a</mark> <mark class=\"green\">b</mark> <mark class=\"note Blue\">c</mark> <mark class=\"mauve\">d</mark> ==e== f == g == h\n===\n"
        let spans = Highlight.spans(in: source, range: NSRange(location: 0, length: (source as NSString).length))
        #expect(spans.map(\.color) == [.yellow, .green, .blue, .yellow, .yellow])
        #expect(spans.map { (source as NSString).substring(with: $0.content) } == ["a", "b", "c", "d", "e"])
    }

    @Test
    func thePickerFindsThePetalUnderThePointer() {
        #expect(HighlightPickerLayout.choice(at: .zero) == HighlightChoice.none)
        for (index, color) in HighlightPickerLayout.order.enumerated() {
            let offset = HighlightPickerLayout.offset(of: index)
            #expect(HighlightPickerLayout.choice(at: CGPoint(x: offset.width, y: offset.height)) == .color(color))
        }
        #expect(HighlightPickerLayout.choice(at: CGPoint(x: 0, y: -HighlightPickerLayout.ring)) == .color(.red), "red at the top")
        #expect(HighlightPickerLayout.choice(at: CGPoint(x: 60, y: 60)) == nil, "the disc's rim is no color")
    }
}

@MainActor
struct HighlightStylingTests {
    private func styled(_ source: String) -> (PaperTextView, NSTextStorage, NSString) {
        let textView = PaperTextView()
        textView.string = source
        textView.syntaxStyler.apply(to: textView)
        return (textView, textView.textStorage!, source as NSString)
    }

    @Test
    func tintsTheTextAndConcealsTheMarkers() {
        let (_, storage, text) = styled("a <mark class=\"green\">done</mark> and ==old== and <mark>**bold**</mark>\n")
        let done = text.range(of: "done")
        var run = NSRange()
        #expect(storage.attribute(.backgroundColor, at: done.location, effectiveRange: &run) as? NSColor == HighlightColor.green.tint)
        #expect(run == done, "the tint covers the text and not the markers")
        #expect(storage.attribute(.foregroundColor, at: done.location, effectiveRange: nil) as? NSColor == Appearance.ink, "the text keeps its ink")
        #expect(storage.attribute(.concealable, at: done.location - 1, effectiveRange: nil) as? Bool == true)
        #expect(storage.attribute(.concealable, at: NSMaxRange(done), effectiveRange: nil) as? Bool == true)
        #expect(storage.attribute(.backgroundColor, at: text.range(of: "old").location, effectiveRange: nil) as? NSColor == HighlightColor.yellow.tint)
        let bold = text.range(of: "bold").location
        #expect(storage.attribute(.backgroundColor, at: bold, effectiveRange: nil) as? NSColor == HighlightColor.yellow.tint)
        #expect((storage.attribute(.font, at: bold, effectiveRange: nil) as? NSFont)?.fontDescriptor.symbolicTraits.contains(.bold) == true)
    }

    @Test
    func staysOutOfCodeAndComments() {
        let (_, storage, text) = styled("`<mark>code</mark>` <!-- <mark>note</mark> --> `==x==`\n```\n<mark>fenced</mark>\n```\n")
        for word in ["code", "note", "x==", "fenced"] {
            let location = text.range(of: word).location
            let color = storage.attribute(.backgroundColor, at: location, effectiveRange: nil) as? NSColor
            #expect(color.map(HighlightColor.isTint) != true, "\(word) is not highlighted")
        }
    }

    @Test
    func theOutlineDropsTheMarkers() {
        let headings = Outline.headings(in: "# A <mark class=\"red\">hot</mark> ==topic==\n")
        #expect(headings.first?.title == "A hot topic")
    }

    @Test
    func applyingIsOneUndoStepAndStylingNeverEditsTheText() throws {
        let textView = PaperTextView()
        let host = TestUndoHost()
        host.attach(to: textView)
        textView.string = "one two three\n"
        textView.setSelectedRange(NSRange(location: 4, length: 3))
        #expect(textView.applyHighlight(.set(.blue), sound: false))
        #expect(textView.string == "one <mark class=\"blue\">two</mark> three\n")
        #expect((textView.string as NSString).substring(with: textView.selectedRange()) == "two")
        host.undoManager.undo()
        #expect(textView.string == "one two three\n")
        #expect(!textView.applyHighlight(.clear, sound: false))
    }
}

/// The picker shows a color on the text before it is chosen, without
/// editing, and edits once on a pick.
@MainActor
struct HighlightPickerTests {
    private func open(_ source: String, selecting word: String) throws -> (PaperTextView, NSWindow, TestUndoHost, NSRange) {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 400), styleMask: [.titled], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        let textView = PaperTextView()
        textView.frame = NSRect(x: 0, y: 0, width: 600, height: 400)
        let host = TestUndoHost()
        host.attach(to: textView)
        window.contentView = textView
        textView.string = source
        textView.syntaxStyler.apply(to: textView)
        let range = (source as NSString).range(of: word)
        textView.setSelectedRange(range)
        let target = try #require(Highlight.target(in: source as NSString, selection: range))
        HighlightPicker.show(for: textView, target: target)
        return (textView, window, host, range)
    }

    private func preview(_ textView: PaperTextView, at location: Int) -> NSColor? {
        textView.layoutManager?.temporaryAttribute(.backgroundColor, atCharacterIndex: location, effectiveRange: nil) as? NSColor
    }

    @Test
    func hoveringPreviewsWithoutEditingAndClosingRestores() throws {
        let source = "one two three\n"
        let (textView, window, host, range) = try open(source, selecting: "two")
        defer { window.close() }
        let picker = try #require(HighlightPicker.open)
        let selected = textView.selectedTextAttributes[.backgroundColor] as? NSColor
        picker.hover(.color(.green))
        #expect(preview(textView, at: range.location) == HighlightColor.green.tint)
        #expect(textView.selectedTextAttributes[.backgroundColor] == nil, "the selection's fill steps aside")
        picker.hover(.color(.red))
        #expect(preview(textView, at: range.location) == HighlightColor.red.tint)
        #expect(textView.string == source)
        #expect(!host.undoManager.canUndo)
        picker.close()
        #expect(preview(textView, at: range.location) == nil)
        #expect(textView.selectedTextAttributes[.backgroundColor] as? NSColor == selected)
        #expect(textView.string == source)
        #expect(HighlightPicker.open == nil)
    }

    @Test
    func pickingEditsOnceAndRemembersTheColor() throws {
        let saved = HighlightColor.current
        defer { HighlightColor.current = saved }
        let (textView, window, host, range) = try open("one two three\n", selecting: "two")
        defer { window.close() }
        let picker = try #require(HighlightPicker.open)
        picker.hover(.color(.purple))
        picker.commit(.color(.purple))
        #expect(textView.string == "one <mark class=\"purple\">two</mark> three\n")
        #expect(HighlightColor.current == .purple)
        #expect(preview(textView, at: range.location) == nil)
        #expect(HighlightPicker.open == nil)
        host.undoManager.undo()
        #expect(textView.string == "one two three\n")
    }
}

/// Renders for review by eye, written only when `PAPER_PROBE_DIR` is set
/// (see RenderProbeTests): the highlights on a page, and the picker.
@MainActor
struct HighlightProbeTests {
    static let sample = """
    # Highlights, a <mark class="pink">probe</mark>

    Color is a fast way to mark meaning: <mark class="green">done</mark>, <mark class="red">priority</mark>, <mark class="pink">an insight</mark>, and the plain <mark>yellow marker</mark> or ==the Obsidian form==.

    Every color in a row: <mark class="red">red</mark> <mark class="orange">orange</mark> <mark>yellow</mark> <mark class="green">green</mark> <mark class="teal">teal</mark> <mark class="blue">blue</mark> <mark class="purple">purple</mark> <mark class="pink">pink</mark>.

    A long one wraps: <mark class="blue">this highlight runs on for long enough that it has to break across two lines of the page, and the band should follow each line separately without covering the gap between them</mark>, then prose again.

    - a list item with <mark class="orange">**bold inside**</mark> a highlight and `code` beside it
    - [ ] a task, <mark class="teal">highlighted</mark>

    > A quote with a <mark class="purple">purple passage</mark> in it.

    This paragraph holds the caret, so its markers show: <mark class="green">visible markers</mark>.

    """

    @Test(arguments: [NSAppearance.Name.aqua, .darkAqua])
    func renderHighlights(appearance: NSAppearance.Name) throws {
        guard let dir = RenderProbeTests.probeDirectory else { return }
        let scrollView = NSScrollView(frame: NSRect(x: 0, y: 0, width: 900, height: 620))
        let textView = PaperTextView()
        scrollView.documentView = textView
        scrollView.drawsBackground = true
        scrollView.backgroundColor = Appearance.canvas
        textView.frame = scrollView.bounds
        textView.string = Self.sample
        scrollView.appearance = NSAppearance(named: appearance)
        textView.setSelectedRange(NSRange(location: (Self.sample as NSString).range(of: "This paragraph").location, length: 0))
        textView.syntaxStyler.apply(to: textView)
        scrollView.layoutSubtreeIfNeeded()
        textView.layoutManager?.ensureLayout(for: textView.textContainer!)
        let rep = try #require(scrollView.bitmapImageRepForCachingDisplay(in: scrollView.bounds))
        scrollView.cacheDisplay(in: scrollView.bounds, to: rep)
        let png = try #require(rep.representation(using: .png, properties: [:]))
        try png.write(to: dir.appendingPathComponent("render-highlights-\(appearance == .aqua ? "light" : "dark").png"))
    }

    @Test(arguments: [NSAppearance.Name.aqua, .darkAqua])
    func renderPicker(appearance: NSAppearance.Name) throws {
        guard let dir = RenderProbeTests.probeDirectory else { return }
        let model = HighlightPickerModel()
        model.isOpen = true
        model.hovered = .color(.green)
        model.current = .yellow
        let size = HighlightPickerLayout.window
        let host = NSHostingView(rootView: HighlightPickerFace(model: model).background(Color(nsColor: Appearance.canvas)))
        host.frame = NSRect(x: 0, y: 0, width: size, height: size)
        host.appearance = NSAppearance(named: appearance)
        host.layoutSubtreeIfNeeded()
        let rep = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: rep)
        let png = try #require(rep.representation(using: .png, properties: [:]))
        try png.write(to: dir.appendingPathComponent("render-highlight-picker-\(appearance == .aqua ? "light" : "dark").png"))
    }
}
