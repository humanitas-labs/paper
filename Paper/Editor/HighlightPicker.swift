import AppKit
import SwiftUI

/// What the picker offers: one of the colors, or no highlight.
enum HighlightChoice: Equatable {
    case color(HighlightColor)
    case none

    var action: Highlight.Action {
        switch self {
        case .color(let color): .set(color)
        case .none: .clear
        }
    }
}

/// The picker's geometry: a disc holding a ring of overlapping petals, one
/// per color, around a center that removes the highlight. Points are
/// measured from the disc's center, y downwards.
enum HighlightPickerLayout {
    static let disc: CGFloat = 124
    static let petal: CGFloat = 32
    static let ring: CGFloat = 36
    static let center: CGFloat = 26
    /// The window around the disc, with room for its glow and the spring's
    /// overshoot.
    static let window: CGFloat = 200

    /// Round the ring by hue, from the top, clockwise. Keys 1 to 8 follow.
    static let order: [HighlightColor] = [.red, .orange, .yellow, .green, .teal, .blue, .purple, .pink]

    static func offset(of index: Int) -> CGSize {
        let angle = -CGFloat.pi / 2 + CGFloat(index) * 2 * .pi / CGFloat(order.count)
        return CGSize(width: ring * cos(angle), height: ring * sin(angle))
    }

    /// The choice under `point`: the center first, then the nearest petal
    /// that covers it.
    static func choice(at point: CGPoint) -> HighlightChoice? {
        if hypot(point.x, point.y) <= center / 2 { return HighlightChoice.none }
        var best: (distance: CGFloat, color: HighlightColor)?
        for (index, color) in order.enumerated() {
            let offset = offset(of: index)
            let distance = hypot(point.x - offset.width, point.y - offset.height)
            if distance <= petal / 2, distance < (best?.distance ?? .infinity) { best = (distance, color) }
        }
        return best.map { .color($0.color) }
    }
}

@MainActor
final class HighlightPickerModel: ObservableObject {
    @Published var isOpen = false
    @Published var hovered: HighlightChoice?
    /// The color the text has now, ringed in the picker.
    var current: HighlightColor?
    /// Whether the disc sits below the text instead of above it.
    var below = false
}

/// The disc as drawn: dark, with a thin rim of the spectrum, the petals
/// blooming out of its middle. The petal under the pointer swells.
struct HighlightPickerFace: View {
    @ObservedObject var model: HighlightPickerModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let spectrum: [Color] = (HighlightPickerLayout.order + [HighlightPickerLayout.order[0]]).map { Color(nsColor: $0.swatch) }

    private var glow: Color {
        if case .color(let color) = model.hovered { return Color(nsColor: color.swatch).opacity(0.4) }
        return .black.opacity(0.3)
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(red: 0.075, green: 0.08, blue: 0.09))
                .overlay(
                    Circle().strokeBorder(
                        AngularGradient(colors: Self.spectrum, center: .center, angle: .degrees(-90)),
                        lineWidth: 1.5
                    )
                )
                .shadow(color: glow, radius: 10, y: 2)
            ForEach(Array(HighlightPickerLayout.order.enumerated()), id: \.element) { index, color in
                let hovered = model.hovered == .color(color)
                let offset = HighlightPickerLayout.offset(of: index)
                Circle()
                    .fill(Color(nsColor: color.swatch))
                    .overlay {
                        if model.current == color { Circle().strokeBorder(.white.opacity(0.9), lineWidth: 1.5) }
                    }
                    .frame(width: HighlightPickerLayout.petal, height: HighlightPickerLayout.petal)
                    .scaleEffect(hovered ? 1.24 : 1)
                    .shadow(color: hovered ? Color(nsColor: color.swatch).opacity(0.7) : .clear, radius: 8)
                    .offset(model.isOpen ? offset : .zero)
                    .zIndex(hovered ? 2 : 0)
            }
            // No highlight: a pale disc struck through.
            Circle()
                .fill(Color(white: 0.96))
                .overlay(
                    Capsule().fill(Color(red: 1, green: 0.27, blue: 0.26))
                        .frame(width: HighlightPickerLayout.center - 8, height: 1.6)
                        .rotationEffect(.degrees(-45))
                )
                .frame(width: HighlightPickerLayout.center, height: HighlightPickerLayout.center)
                .scaleEffect(model.hovered == HighlightChoice.none ? 1.2 : 1)
                .zIndex(3)
        }
        .frame(width: HighlightPickerLayout.disc, height: HighlightPickerLayout.disc)
        .scaleEffect(model.isOpen ? 1 : 0.2, anchor: model.below ? .top : .bottom)
        .opacity(model.isOpen ? 1 : 0)
        .frame(width: HighlightPickerLayout.window, height: HighlightPickerLayout.window)
        .animation(reduceMotion ? nil : .spring(duration: 0.36, bounce: 0.32), value: model.isOpen)
        .animation(reduceMotion ? nil : .spring(duration: 0.22, bounce: 0.35), value: model.hovered)
    }
}

/// Follows the pointer over the disc. The window never becomes key, so the
/// text keeps its selection and its caret; tracking is always active.
private final class HighlightPickerSurface: NSView {
    var hover: ((HighlightChoice?) -> Void)?
    var pick: ((HighlightChoice) -> Void)?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(
            rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self
        ))
    }

    private func choice(for event: NSEvent) -> HighlightChoice? {
        let point = convert(event.locationInWindow, from: nil)
        return HighlightPickerLayout.choice(at: CGPoint(x: point.x - bounds.midX, y: bounds.midY - point.y))
    }

    override func hitTest(_ point: NSPoint) -> NSView? { frame.contains(point) ? self : nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseMoved(with event: NSEvent) { hover?(choice(for: event)) }
    override func mouseEntered(with event: NSEvent) { hover?(choice(for: event)) }
    override func mouseExited(with event: NSEvent) { hover?(nil) }
    override func mouseDown(with event: NSEvent) {}
    override func mouseUp(with event: NSEvent) {
        if let choice = choice(for: event) { pick?(choice) }
    }
}

/// The picker over a text view: shows each color on the text as the
/// pointer passes over it, without editing, and applies the one clicked.
@MainActor
final class HighlightPicker {
    /// The one picker open, if any.
    private(set) static var open: HighlightPicker?

    private let textView: PaperTextView
    private let target: Highlight.Target
    private let selection: NSRange
    private let model = HighlightPickerModel()
    private let panel: NSPanel
    private var monitor: Any?
    private var observers: [NSObjectProtocol] = []
    private var savedSelectionAttributes: [NSAttributedString.Key: Any]?
    private var closed = false

    static func show(for textView: PaperTextView, target: Highlight.Target) {
        open?.close()
        guard let window = textView.window else { return }
        let picker = HighlightPicker(textView: textView, target: target)
        open = picker
        picker.present(over: window)
    }

    private init(textView: PaperTextView, target: Highlight.Target) {
        self.textView = textView
        self.target = target
        selection = textView.selectedRange()
        model.current = target.existing?.color
        let size = HighlightPickerLayout.window
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: size, height: size),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isReleasedWhenClosed = false
        let surface = HighlightPickerSurface(frame: NSRect(x: 0, y: 0, width: size, height: size))
        let face = NSHostingView(rootView: HighlightPickerFace(model: model))
        face.frame = surface.bounds
        face.autoresizingMask = [.width, .height]
        surface.addSubview(face)
        surface.hover = { [weak self] in self?.hover($0) }
        surface.pick = { [weak self] in self?.commit($0) }
        panel.contentView = surface
    }

    private func present(over window: NSWindow) {
        // Above the first line of the text; below it when there is no room.
        let anchor = textView.firstRect(forCharacterRange: target.content, actualRange: nil)
        let size = HighlightPickerLayout.window
        let inset = (size - HighlightPickerLayout.disc) / 2
        var origin = NSPoint(x: anchor.midX - size / 2, y: anchor.maxY + 8 - inset)
        if let screen = window.screen?.visibleFrame {
            if origin.y + size - inset > screen.maxY {
                model.below = true
                origin.y = anchor.minY - 8 - size + inset
            }
            origin.x = min(max(origin.x, screen.minX - inset), screen.maxX - size + inset)
        }
        panel.setFrameOrigin(origin)
        window.addChildWindow(panel, ordered: .above)
        panel.orderFront(nil)
        DispatchQueue.main.async { [model] in model.isOpen = true }

        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown, .rightMouseDown, .scrollWheel]) { [weak self] event in
            guard let self else { return event }
            return self.handle(event)
        }
        observers.append(NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: window, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.close() } })
        observers.append(NotificationCenter.default.addObserver(
            forName: NSText.didChangeNotification, object: textView, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.close() } })
    }

    /// Esc closes with nothing changed; 1 to 8 pick a color and 0 removes
    /// the highlight; Return takes the one under the pointer, or the
    /// color last picked when the pointer is on none. Anything
    /// else, a click elsewhere or a scroll, closes and goes on its way.
    private func handle(_ event: NSEvent) -> NSEvent? {
        switch event.type {
        case .keyDown:
            if event.keyCode == 53 { close(); return nil }
            let plain = event.modifierFlags.intersection([.command, .control, .option]).isEmpty
            if plain, let character = event.charactersIgnoringModifiers, let digit = Int(character) {
                if digit == 0 { commit(.none); return nil }
                if digit <= HighlightPickerLayout.order.count {
                    commit(.color(HighlightPickerLayout.order[digit - 1]))
                    return nil
                }
            }
            if plain, event.keyCode == 36 { commit(model.hovered ?? .color(HighlightColor.current)); return nil }
            close()
            return event
        case .leftMouseDown, .rightMouseDown:
            if event.window === panel { return event }
            close()
            return event
        default:
            close()
            return event
        }
    }

    /// Shows `choice` on the text without editing it: the tint is laid
    /// over the layout, and the selection's own fill steps aside so the
    /// color can be seen.
    func hover(_ choice: HighlightChoice?) {
        guard !closed, model.hovered != choice else { return }
        model.hovered = choice
        guard let layoutManager = textView.layoutManager else { return }
        layoutManager.removeTemporaryAttribute(.backgroundColor, forCharacterRange: target.content)
        guard let choice else {
            restoreSelectionAttributes()
            return
        }
        if savedSelectionAttributes == nil {
            savedSelectionAttributes = textView.selectedTextAttributes
            textView.selectedTextAttributes = [:]
        }
        let tint: NSColor = switch choice {
        case .color(let color): color.tint
        case .none: .clear
        }
        layoutManager.addTemporaryAttribute(.backgroundColor, value: tint, forCharacterRange: target.content)
    }

    private func restoreSelectionAttributes() {
        guard let saved = savedSelectionAttributes else { return }
        textView.selectedTextAttributes = saved
        savedSelectionAttributes = nil
    }

    func commit(_ choice: HighlightChoice) {
        guard !closed else { return }
        let textView = textView
        let selection = selection
        close()
        if case .color(let color) = choice { HighlightColor.current = color }
        textView.setSelectedRange(selection)
        textView.applyHighlight(choice.action, sound: false)
    }

    func close() {
        guard !closed else { return }
        closed = true
        if Self.open === self { Self.open = nil }
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        if let layoutManager = textView.layoutManager {
            let length = textView.textStorage?.length ?? 0
            let range = NSIntersectionRange(target.content, NSRange(location: 0, length: length))
            layoutManager.removeTemporaryAttribute(.backgroundColor, forCharacterRange: range)
        }
        restoreSelectionAttributes()
        model.hovered = nil
        model.isOpen = false
        let panel = panel
        // Long enough for the disc to shrink away.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            panel.parent?.removeChildWindow(panel)
            panel.orderOut(nil)
        }
    }
}
