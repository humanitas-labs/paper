import AppKit
import SwiftUI

/// One line of the library's menu.
struct LibraryMenuItem: Identifiable {
    let id = UUID()
    let title: String
    /// A line glyph on the library's 24 pt grid.
    let glyph: AnyShape
    var hint: String = ""
    /// A plus badge at the glyph's top right, as the iPhone's New Folder.
    var badged = false
    let action: () -> Void

    init(title: String, glyph: some Shape, hint: String = "", badged: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.glyph = AnyShape(glyph)
        self.hint = hint
        self.badged = badged
        self.action = action
    }
}

/// A right click in the library: where it landed, in the window's content
/// from its top left, and what it offers.
struct LibraryMenuRequest: Identifiable {
    let id = UUID()
    let point: CGPoint
    let items: [LibraryMenuItem]
}

/// The library's menu, after Spatial's: a soft wash settles over the grid
/// and a rounded card grows out from the pointer. A click on a line acts
/// and closes it; a click anywhere else, or Escape, only closes it.
struct LibraryMenuLayer: View {
    @Binding var request: LibraryMenuRequest?

    static let width: CGFloat = 292
    static let rowHeight: CGFloat = 42
    static let inset: CGFloat = 8
    /// Spatial's card is full size about a tenth of a second after the
    /// click, a touch past it, then settles.
    static let grow = Animation.spring(duration: 0.22, bounce: 0.25)
    static let wash = Animation.easeOut(duration: 0.22)

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                if let request {
                    LibraryPalette.background.opacity(0.6)
                        .contentShape(Rectangle())
                        .onTapGesture { close() }
                        .transition(.opacity.animation(Self.wash))
                    let place = placement(for: request, in: proxy.size)
                    LibraryMenuCard(items: request.items, close: close)
                        .frame(width: Self.width)
                        .offset(x: place.origin.x, y: place.origin.y)
                        // The transition scales the whole layer about the
                        // click itself: an offset does not move a view's
                        // frame, so a scale anchored in the card's own
                        // frame grew from the window's corner and slid
                        // over the pointer. This way the click stays put
                        // and the card grows out of it.
                        .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                        .transition(
                            .scale(scale: 0.3, anchor: place.anchor).combined(with: .opacity)
                                .animation(Self.grow)
                        )
                        .id(request.id)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
        }
        .ignoresSafeArea()
        .onExitCommand { close() }
    }

    private func close() {
        withAnimation(Self.wash) { request = nil }
    }

    /// The card opens down and to the right of the pointer, and turns the
    /// other way at the window's edges. It grows from the pointer: the
    /// anchor is the click, in the whole layer's unit square.
    private func placement(for request: LibraryMenuRequest, in size: CGSize) -> (origin: CGPoint, anchor: UnitPoint) {
        let height = CGFloat(request.items.count) * Self.rowHeight + Self.inset * 2
        let margin: CGFloat = 12
        var x = request.point.x
        var y = request.point.y
        if x + Self.width + margin > size.width { x = request.point.x - Self.width }
        if y + height + margin > size.height { y = request.point.y - height }
        x = min(max(x, margin), max(size.width - Self.width - margin, margin))
        y = min(max(y, margin), max(size.height - height - margin, margin))
        // The click, in the layer's unit square.
        let anchor = UnitPoint(x: request.point.x / max(size.width, 1), y: request.point.y / max(size.height, 1))
        return (CGPoint(x: x, y: y), anchor)
    }
}

private struct LibraryMenuCard: View {
    let items: [LibraryMenuItem]
    let close: () -> Void
    static let shape = RoundedRectangle(cornerRadius: 21, style: .continuous)

    var body: some View {
        VStack(spacing: 0) {
            ForEach(items) { item in
                LibraryMenuRow(item: item) {
                    close()
                    item.action()
                }
            }
        }
        .padding(LibraryMenuLayer.inset)
        .background {
            Self.shape
                .fill(MenuPalette.fill)
                .shadow(color: .black.opacity(MenuPalette.shadowOpacity), radius: 30, y: 22)
        }
        .overlay(Self.shape.strokeBorder(MenuPalette.rim, lineWidth: 1))
    }
}

private struct LibraryMenuRow: View {
    static let glyphStyle = StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round)
    let item: LibraryMenuItem
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Group {
                    if item.badged {
                        PlusBadgedGlyph(glyph: item.glyph, style: Self.glyphStyle)
                    } else {
                        item.glyph.stroke(style: Self.glyphStyle)
                    }
                }
                .frame(width: 20, height: 20)
                .frame(width: 22)
                Text(item.title)
                    .font(.system(size: 14, weight: .regular))
                    .lineLimit(1)
                Spacer(minLength: 12)
                if !item.hint.isEmpty {
                    Text(item.hint)
                        .font(.system(size: 13))
                        .foregroundStyle(MenuPalette.hint)
                }
            }
            .foregroundStyle(MenuPalette.ink)
            .padding(.horizontal, 18)
            .frame(height: LibraryMenuLayer.rowHeight)
            .background {
                // The line under the pointer: a lighter tile with a rim.
                let tile = RoundedRectangle(cornerRadius: 14, style: .continuous)
                tile.fill(MenuPalette.hover)
                    .overlay(tile.strokeBorder(MenuPalette.hoverRim, lineWidth: 1))
                    .opacity(hovering ? 1 : 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

@MainActor
enum MenuPalette {
    // Dark tones sampled from Spatial's menu.
    static let fill = color(dark: 0x1B1E20, light: 0xF3F4F5)
    static let rim = color(dark: 0x27292C, light: 0xF8F9FA)
    static let ink = color(dark: 0xECEDEE, light: 0x1D2023)
    static let hint = color(dark: 0x8A8F96, light: 0x86898D)
    static let hover = color(dark: 0x2E3033, light: 0xE7E9EB)
    static let hoverRim = color(dark: 0x3C3E41, light: 0xDDE0E2)
    static var shadowOpacity: Double { 0.28 }

    private static func color(dark: UInt32, light: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(
                srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1
            )
        })
    }
}

/// Renaming, as Spatial asks for a name: the page dims and one wide field
/// in large type grows in the middle of the window, with nothing else.
/// Return keeps the name; Esc or a click on the dimmed page leaves the old
/// one, and the field draws back.
struct LibraryRenameLayer: View {
    @Binding var isOn: Bool
    @Binding var text: String
    let commit: () -> Void
    @FocusState private var focused: Bool
    private static let height: CGFloat = 64
    private static let shape = RoundedRectangle(cornerRadius: 32, style: .continuous)

    var body: some View {
        GeometryReader { proxy in
            // The `if` sits inside the stack, as the menu's does: straight
            // under the reader its transitions did not run.
            ZStack {
                if isOn {
                    LibraryPalette.background.opacity(0.72)
                        .contentShape(Rectangle())
                        .onTapGesture { close() }
                        .transition(.opacity.animation(LibraryMenuLayer.wash))
                    TextField("Name", text: $text)
                        .textFieldStyle(.plain)
                        .font(.system(size: 26, weight: .regular))
                        .foregroundStyle(MenuPalette.ink)
                        .focused($focused)
                        .onSubmit {
                            commit()
                            close()
                        }
                        .onExitCommand { close() }
                        .padding(.horizontal, 30)
                        .frame(width: min(800, max(280, proxy.size.width - 48)), height: Self.height)
                        .background(
                            Self.shape.fill(MenuPalette.fill)
                                .overlay(Self.shape.strokeBorder(MenuPalette.rim, lineWidth: 1))
                                .shadow(color: .black.opacity(MenuPalette.shadowOpacity), radius: 24, y: 12)
                        )
                        .onAppear { focused = true }
                        .transition(.scale(scale: 0.3).combined(with: .opacity).animation(LibraryMenuLayer.grow))
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .ignoresSafeArea()
    }

    private func close() {
        withAnimation(LibraryMenuLayer.wash) { isOn = false }
    }
}
