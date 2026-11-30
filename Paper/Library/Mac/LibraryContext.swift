import AppKit

/// What a library window shows, for the Ambient Context Protocol: the
/// folder, its folders and notes, which are picked and which is under the
/// pointer. The grid keeps it current; Paper's provider reads it.
struct LibrarySnapshot: Equatable {
    var folders: [FolderListing.Folder] = []
    var notes: [FolderListing.Note] = []
    var hidden: Set<URL> = []
    var selection: Set<URL> = []
    var hovered: URL?
}

extension LibraryNavigation {
    /// Posted, with the navigation as its object, whenever what the
    /// library shows may have changed.
    static let contextDidChange = Notification.Name("paper.library.contextDidChange")

    /// Where a card is on screen, or nil when it is not drawn (scrolled
    /// out of the grid, which draws only the rows near view).
    func screenFrame(of url: URL) -> NSRect? {
        guard let frame = frames?[url], let window, let content = window.contentView else { return nil }
        let inContent = NSRect(
            x: frame.minX, y: content.isFlipped ? frame.minY : content.bounds.height - frame.maxY,
            width: frame.width, height: frame.height
        )
        let onScreen = window.convertToScreen(content.convert(inContent, to: nil))
        // A card scrolled under the toolbar or past the foot is not seen.
        return onScreen.intersects(window.convertToScreen(content.convert(content.bounds, to: nil))) ? onScreen : nil
    }
}

/// The library windows as context elements. Ids are minted once per
/// window, folder shown and item, and kept while they live.
@MainActor
final class LibraryContextTree {
    private final class Ref {
        weak var navigation: LibraryNavigation?
        let url: URL?
        init(_ navigation: LibraryNavigation, _ url: URL?) {
            self.navigation = navigation
            self.url = url
        }
    }

    /// The most items reported for one folder; past it the list says so.
    static let itemLimit = 1000

    /// The items to report: those in view, picked, or under the pointer.
    /// Nil when none is in view at all, which is a window with no cards
    /// placed yet, not an empty one.
    static func inView(_ urls: [URL], selection: Set<URL>, hovered: URL?, isSeen: (URL) -> Bool) -> Set<URL>? {
        let seen = Set(urls.filter(isSeen))
        guard !seen.isEmpty else { return nil }
        return seen.union(selection).union(hovered.map { [$0] } ?? [])
    }

    /// How many of each kind `urls` holds; a kind with none is left out.
    static func counts(_ urls: [URL]) -> [LibraryKind: Int] {
        urls.reduce(into: [:]) { $0[LibraryKind.of($1) ?? .note, default: 0] += 1 }
    }

    /// `24 notes, 3 images, 5 folders`: each kind there is, then the
    /// folders; `empty` for a folder with nothing shown.
    static func summary(_ counts: [LibraryKind: Int], folders: Int) -> String {
        func count(_ n: Int, _ one: String, _ many: String) -> String { "\(n) \(n == 1 ? one : many)" }
        var parts: [String] = []
        for (kind, one, many) in [
            (LibraryKind.note, "note", "notes"), (.pdf, "PDF", "PDFs"), (.image, "image", "images"), (.video, "video", "videos"),
            (.audio, "audio file", "audio files"),
        ] {
            if let n = counts[kind], n > 0 { parts.append(count(n, one, many)) }
        }
        if folders > 0 { parts.append(count(folders, "folder", "folders")) }
        return parts.isEmpty ? "empty" : parts.joined(separator: ", ")
    }

    /// What is picked, for the same line: `3 images selected` when it is
    /// all of a kind, `4 items selected` for a mixed bag.
    static func picked(_ counts: [LibraryKind: Int], folders: Int) -> String {
        let kinds = counts.values.filter { $0 > 0 }.count + (folders > 0 ? 1 : 0)
        guard kinds == 1 else { return "\(counts.values.reduce(folders, +)) items selected" }
        return summary(counts, folders: folders) + " selected"
    }

    private var counter = 0
    private var issued: [String: Ref] = [:]
    private var known: [String: String] = [:]

    func owns(_ id: String) -> Bool { issued[id] != nil }

    /// A library window, its folder as a `List`, and a `Row` for each
    /// folder and note in it:
    ///
    ///     Window [library] → List [folder] → Row [folder | note]
    func element(for navigation: LibraryNavigation, front: Bool) -> ContextElement {
        let snapshot = navigation.snapshot
        let folder = navigation.folder
        var rows: [ContextElement] = []
        for item in snapshot.folders {
            var row = ContextElement(
                id: id("item", navigation, item.url), role: .row, subrole: "folder", title: item.name,
                url: item.url.absoluteString, selected: snapshot.selection.contains(item.url),
                hovered: front && snapshot.hovered == item.url,
                attributes: ["item_count": .integer(item.itemCount)]
            )
            if snapshot.hidden.contains(item.url) { row.attributes?["hidden"] = .bool(true) }
            rows.append(row)
        }
        for note in snapshot.notes {
            var attributes: [String: ContextValue] = ["file_name": .string(note.url.lastPathComponent)]
            if snapshot.hidden.contains(note.url) { attributes["hidden"] = .bool(true) }
            rows.append(ContextElement(
                id: id("item", navigation, note.url), role: .row, subrole: LibraryKind.of(note.url)?.rawValue ?? "note", title: note.title,
                url: note.url.absoluteString, selected: snapshot.selection.contains(note.url),
                hovered: front && snapshot.hovered == note.url, attributes: attributes
            ))
        }
        // Each kind counted for what it is: a picture is not a note.
        let counts = Self.counts(snapshot.notes.map(\.url))
        var listAttributes: [String: ContextValue] = [
            "folders": .integer(snapshot.folders.count),
            "notes": .integer(counts[.note] ?? 0),
        ]
        for (kind, key) in [(LibraryKind.pdf, "pdfs"), (.image, "images"), (.video, "videos"), (.audio, "audio")] {
            if let count = counts[kind] { listAttributes[key] = .integer(count) }
        }
        // Only what the user can see, with what is picked or under the
        // pointer: a folder of hundreds told in full buries the few cards
        // the user means, and the host cut the list anyway. The counts
        // above still say how much the folder holds. When no card's place
        // is known (the window is not drawn yet), the whole list goes.
        let all = snapshot.folders.map(\.url) + snapshot.notes.map(\.url)
        let seen = Self.inView(all, selection: snapshot.selection, hovered: snapshot.hovered) { navigation.screenFrame(of: $0) != nil }
        if let seen {
            rows = zip(all, rows).filter { seen.contains($0.0) }.map(\.1)
            if rows.count < all.count {
                listAttributes["truncated"] = .bool(true)
                listAttributes["rows"] = .string("in view")
            }
        }
        if rows.count > Self.itemLimit {
            rows = Array(rows.prefix(Self.itemLimit))
            listAttributes["truncated"] = .bool(true)
        }
        let list = ContextElement(
            id: id("folder", navigation, folder), role: .list, subrole: "folder", title: folder.lastPathComponent,
            url: folder.absoluteString, focused: front, children: rows, attributes: listAttributes
        )
        var window = ContextElement(
            id: id("libwin", navigation, nil), role: .window, subrole: "library", focused: front, children: [list]
        )
        if let shown = navigation.window, !shown.isVisible || shown.isMiniaturized { window.visible = false }
        return window
    }

    /// The line a host shows for a library in front: the folder, and what
    /// is picked in it, or what it holds when nothing is.
    ///
    ///     Renaissance · 3 images selected
    ///     Renaissance · 4 items selected
    ///     Renaissance · Thesis.md
    ///     Renaissance · 24 notes, 3 images, 5 folders
    func display(for navigation: LibraryNavigation) -> ContextDisplay {
        let snapshot = navigation.snapshot
        let detail: String
        if snapshot.selection.count == 1, let url = snapshot.selection.first {
            detail = url.lastPathComponent
        } else if !snapshot.selection.isEmpty {
            let folders = Set(snapshot.folders.map(\.url)).intersection(snapshot.selection)
            detail = Self.picked(Self.counts(snapshot.selection.filter { !folders.contains($0) }), folders: folders.count)
        } else {
            detail = Self.summary(Self.counts(snapshot.notes.map(\.url)), folders: snapshot.folders.count)
        }
        return ContextDisplay(title: navigation.folder.lastPathComponent, detail: detail)
    }

    func locate(_ id: String) -> ContextLocation? {
        guard let ref = issued[id] else { return nil }
        guard let navigation = ref.navigation, let window = navigation.window else { return .gone(id) }
        // Minimized or on another space, the window is there but not seen.
        guard window.isVisible, !window.isMiniaturized else { return ContextLocation(id: id, state: .offscreen, window: window.windowNumber) }
        if id.hasPrefix("libwin-") || id.hasPrefix("folder-") {
            if id.hasPrefix("folder-"), ref.url != navigation.folder { return .gone(id) }
            return ContextLocation(
                id: id, state: .visible, rects: [ContextGeometry.global(window.frame)], window: window.windowNumber
            )
        }
        guard let url = ref.url else { return .gone(id) }
        let snapshot = navigation.snapshot
        guard snapshot.folders.contains(where: { $0.url == url }) || snapshot.notes.contains(where: { $0.url == url })
        else { return .gone(id) }
        guard let frame = navigation.screenFrame(of: url) else {
            return ContextLocation(id: id, state: .offscreen, window: window.windowNumber)
        }
        return ContextLocation(
            id: id, state: .visible, rects: [ContextGeometry.global(frame)], window: window.windowNumber
        )
    }

    private func id(_ kind: String, _ navigation: LibraryNavigation, _ url: URL?) -> String {
        let key = "\(kind)|\(ObjectIdentifier(navigation).hashValue)|\(url?.path ?? "")"
        if let id = known[key], issued[id]?.navigation != nil { return id }
        counter += 1
        let id = "\(kind)-\(counter)"
        issued[id] = Ref(navigation, url)
        known[key] = id
        return id
    }
}
