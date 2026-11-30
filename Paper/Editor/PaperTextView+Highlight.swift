import AppKit

/// Highlighting (Format ▸ Highlight ⇧⌘H, and the text's own menu). The
/// edit is computed by `Highlight`; this applies it.
extension PaperTextView {
    /// ⇧⌘H: the color picker, over the selection, the word under the
    /// caret, or the highlight the caret sits in.
    @objc func highlightText(_ sender: Any?) {
        guard isEditable, !hasMarkedText(),
              let target = Highlight.target(in: string as NSString, selection: selectedRange()) else {
            NSSound.beep()
            return
        }
        HighlightPicker.show(for: self, target: target)
    }

    /// Carries out `action` at the selection as one undo step. False when
    /// there was nothing to do: no text under the caret, or a selection
    /// that runs past its line.
    @discardableResult
    func applyHighlight(_ action: Highlight.Action, sound: Bool = true) -> Bool {
        guard isEditable, !hasMarkedText(),
              let edit = Highlight.edit(action, in: string as NSString, selection: selectedRange()) else {
            if sound { NSSound.beep() }
            return false
        }
        breakUndoCoalescing()
        guard shouldChangeText(in: edit.range, replacementString: edit.replacement) else { return false }
        textStorage?.replaceCharacters(in: edit.range, with: edit.replacement)
        didChangeText()
        setSelectedRange(edit.selection)
        breakUndoCoalescing()
        return true
    }

    /// The text's menu leads with Highlight.
    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = super.menu(for: event)
        guard isEditable, let menu else { return menu }
        let item = NSMenuItem(title: "Highlight", action: #selector(highlightText(_:)), keyEquivalent: "")
        item.target = self
        menu.insertItem(item, at: 0)
        menu.insertItem(.separator(), at: 1)
        return menu
    }
}
