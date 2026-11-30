import AppKit
import SwiftUI

/// A folder opened in Paper, as the iPhone library shows one: its folders as
/// folder cards, then its notes as miniatures of the page, newest first, in
/// a grid that scrolls down and never pans. A click walks into a folder or
/// opens a note in its own window, as in Spatial. Back and forward in the
/// window's toolbar walk back out, as far as the folder opened.
struct LibraryView: View {
    /// Where the library is and has been; the window's toolbar drives it too.
    @ObservedObject var navigation: LibraryNavigation
    @State private var listing = FolderListing()
    @State private var loaded = false
    @State private var watcher: FolderWatcher?
    @State private var lastOutsideClick: (url: URL, at: Date)?
    /// The menu a right click opened, while it is up.
    @State private var menu: LibraryMenuRequest?
    /// Where the cards are, for clicks and the rubber band to find them.
    /// Kept out of the view's state: the frames change on every frame of
    /// a scroll, and nothing is drawn from them.
    @State private var cards = CardFrames()
    /// The cards picked, by dragging a rectangle across them or by
    /// ⌘-clicking. The toast at the foot of the window acts on them; a
    /// click anywhere else lets go of them.
    @State private var selection: Set<URL> = []
    /// The tile a ⇧-click's run starts from: the last one clicked alone or with ⌘.
    @State private var pickAnchor: URL?
    /// The rectangle being dragged, in the window's content.
    @State private var marquee: CGRect?
    /// What was picked when the drag began, kept when ⌘ is held.
    @State private var marqueeBase: Set<URL> = []
    /// A drag that ends over a card must not also click it.
    @State private var dragEnded = Date.distantPast
    /// Where the toast is, so a click on it is not a click off the cards.
    @State private var toastFrame = CGRect.zero
    /// The library's width, to keep the band off the scroller.
    @State private var width: CGFloat = 0
    /// The page's right edge in the window, short of the scroller when
    /// one shows: the controls line up with the cards under them.
    @State private var pageRight: CGFloat = 0
    /// Shown when the library shows hidden items: the ones Finder hides.
    @State private var hiddenItems: Set<URL> = []
    @State private var themeGeneration = 0
    /// The card the rename sheet is for.
    @State private var renameTarget: URL?
    /// The folder the listing is of; until the new folder's arrives, the
    /// last folder's cards are not drawn under the new name.
    @State private var listedFolder: URL?
    @AppStorage(FolderListing.showsHiddenKey) private var showsHidden = false
    @Environment(\.colorScheme) private var colorScheme
    @State private var hovered: HoverTarget?
    /// While the grid scrolls, cards passing under a still pointer are not
    /// hovered: each hover would redraw the page mid-scroll, as Finder
    /// also leaves them be.
    @State private var scrolling = false
    /// Where the page is scrolled to, for vim's `gg` and `G`.
    @State private var scrollPosition = ScrollPosition()
    /// When `g` was last pressed: a second within the moment is `gg`.
    @State private var lastG = Date.distantPast
    @State private var renaming = false
    @State private var renameText = ""
    /// The folder card a drag is held over.
    @State private var dropTarget: URL?
    /// The tab a carried card is held over.
    @State private var dropTab: UUID?
    /// What the drag in progress does, decided as it begins.
    @State private var dragMode: DragMode?
    private enum DragMode { case marquee, cards, ignored }
    /// The cards lifted out of the grid and following the pointer.
    @State private var carried: CarriedCards?
    /// Cards leaving or rejoining the grid by the drag: they fly, and do
    /// not shrink or grow as a deleted or new card does.
    @State private var inFlight: Set<URL> = []
    @Namespace private var liftSpace
    /// How the notes are grouped and sorted, in every library window.
    @AppStorage(LibraryGrouping.storageKey) private var groupingStorage = "none"
    @AppStorage(LibrarySort.storageKey) private var sortStorage = LibrarySort.modified.rawValue
    /// Which kinds of card show, in every library window.
    @AppStorage(LibraryFilter.storageKey) private var filterStorage = LibraryFilter.all.rawValue
    /// No search for now; its control is put away.
    private let query = ""
    /// Each note's frontmatter, read after the listing, for grouping.
    @State private var properties: [URL: [String: String]] = [:]
    /// When each note's file was made, read only once the grouping or
    /// the sort goes by it.
    @State private var created: [URL: Date] = [:]
    /// The arrangement last worked out, and what it was worked out from.
    @State private var memo = ArrangementMemo()
    /// Paper's pins: the pinned notes of the folder shown lead the page.
    @ObservedObject private var pinStore: PinStore
    /// False only for an offscreen snapshot, which cannot draw a scroll view.
    private let scrolls: Bool

    private var folder: URL { navigation.folder }

    /// `listing`, when given, is shown at once instead of loading first.
    init(navigation: LibraryNavigation, listing: FolderListing? = nil, scrolls: Bool = true, pinStore: PinStore = .shared) {
        self.navigation = navigation
        self.scrolls = scrolls
        self.pinStore = pinStore
        if let listing {
            _listing = State(initialValue: listing)
            _loaded = State(initialValue: true)
        }
    }

    private let folderColumns = [GridItem(.adaptive(minimum: 200, maximum: 280), spacing: 18)]
    private let noteColumns = [GridItem(.adaptive(minimum: 150, maximum: 210), spacing: 18)]

    var body: some View {
        observing(library)
    }

    private var library: some View {
        VStack(spacing: 0) {
            Group {
                if scrolls {
                    ScrollView { page }
                        .scrollPosition($scrollPosition)
                        .onScrollPhaseChange { _, phase in
                            let moving = phase != .idle
                            guard moving != scrolling else { return }
                            scrolling = moving
                            if moving { hovered = nil }
                        }
                        .environment(\.libraryScrolling, scrolling)
                        // Each folder opens at its top, on a fresh grid.
                        .id(folder)
                        // In full screen the system's toolbar is put
                        // away; the same header is drawn on the page.
                        .safeAreaInset(edge: .top, spacing: 0) {
                            if navigation.fullScreen { LibraryHeader(navigation: navigation) }
                        }
                } else {
                    page.frame(maxHeight: .infinity, alignment: .top)
                }
            }
        }
        // A click on empty space lets go of what is picked; cards take
        // their own clicks first.
        .background {
            LibraryPalette.background.ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { deselect() }
        }
        // A drag anywhere below the toolbar draws the rubber band.
        .contentShape(Rectangle())
        .simultaneousGesture(marqueeGesture)
        // Files dropped on the page from elsewhere move into the folder
        // shown; a folder card takes a drop on it for itself.
        .dropDestination(for: URL.self) { dropped, _ in
            LibraryDrag.shared.drop(dropped, into: folder) { self.dropped() }
        }
        // The folder's name, after the arrows: the toolbar's in a window,
        // the drawn header's in full screen.
        .overlay(alignment: .topLeading) {
            LibraryFolderTitle(folder: folder)
                .frame(height: 52)
                .padding(.leading, navigation.fullScreen ? 94 : 181)
                .ignoresSafeArea()
        }
        // Across from the folder's name: how many are picked, the
        // grouping and the sort.
        .overlay(alignment: .topTrailing) {
            LibraryControls(
                selectionCount: selection.count, grouped: grouping != .none, filtered: filter != .all,
                showGroupMenu: showGroupMenu, showSortMenu: showSortMenu, showFilterMenu: showFilterMenu
            )
            .frame(height: 52)
            // The last glyph ends where the cards do: the page's 32-point
            // margin, less the 7 points a button keeps around its glyph.
            .padding(.trailing, pageRight > 0 && width > 0 ? max(14, width - pageRight + 32 - 7) : 25)
            .ignoresSafeArea()
        }
        .overlay(MarqueeLayer(rect: marquee))
        // Tabs, once there are two, at the foot of the window.
        .overlay(alignment: .bottom) {
            if navigation.tabs.count > 1 {
                LibraryTabBar(navigation: navigation, dropTab: dropTab)
                    .padding(.bottom, 16)
                    .transition(.opacity.combined(with: .offset(y: 8)))
            }
        }
        .animation(.spring(duration: 0.3, bounce: 0.15), value: navigation.tabs.count > 1)
        // A note's file name under the card the pointer is on. Drawn over
        // the whole grid: hung from the card itself it fell behind the
        // row below.
        .overlay(HoverLabelLayer(target: menu == nil ? hovered : nil))
        .overlay(alignment: .bottom) {
            if !selection.isEmpty {
                LibrarySelectionToast(
                    move: moveSelection,
                    rename: selection.count == 1 ? { beginRename() } : nil,
                    trash: trashSelection
                )
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { toastFrame = $0 }
                .padding(.bottom, navigation.tabs.count > 1 ? 22 + 44 : 22)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(LibraryMotion.selectionSpring, value: selection.isEmpty)
        .overlay(LibraryRenameLayer(
            isOn: $renaming, text: $renameText, commit: renameSelection
        ))
        .overlay(carriedLayer)
        .overlay(LibraryMenuLayer(request: $menu))
        .onReceive(navigation.secondaryClicks) { secondaryClick(at: $0) }
        .onReceive(navigation.primaryClicks) { primaryClick(at: $0) }
        // Spatial's style of pointer over the whole library.
        .pointerStyle(LibraryPointer.style)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .background(keyCommands)
        .onAppear {
            navigation.frames = cards
            publishContext()
        }
        // A theme change redraws the library in the theme's colors.
        .id(themeGeneration)
        .onReceive(NotificationCenter.default.publisher(for: Configuration.didChangeNotification)) { _ in
            themeGeneration += 1
        }
        .task(id: folder) {
            selection.removeAll()
            cards.local.removeAll()
            hovered = nil
            await reload(arriving: true)
            watch()
        }
        .onDisappear {
            watcher?.cancel()
            watcher = nil
        }
    }

    /// What the library follows: settings, and what agent apps are told it
    /// shows.
    private func observing(_ view: some View) -> some View {
        view
            .onChange(of: showsHidden) { Task { await reload() } }
        // What agent apps are told the library shows.
            .onChange(of: listing.folders) { publishContext() }
            .onChange(of: listing.notes) { publishContext() }
            .onChange(of: hiddenItems) { publishContext() }
            .onChange(of: selection) { publishContext() }
            .onChange(of: hovered?.url) { publishContext() }
            .onChange(of: properties) { publishContext() }
            .modifier(Arrangement(
                created: created, grouping: groupingStorage, sort: sortStorage, filter: filterStorage, pins: pinStore.pins,
                changed: publishContext
            ))
            .task(id: listing.notes) { await readProperties() }
            .task(id: CreatedNeed(notes: listing.notes, wanted: grouping == .created || sort == .created)) {
                await readCreated()
            }
    }

    /// Tells of a change in how the notes are arranged. Apart from the
    /// rest of what the library follows, to keep that chain short enough
    /// for the compiler.
    private struct Arrangement: ViewModifier {
        let created: [URL: Date]
        let grouping: String
        let sort: String
        let filter: String
        let pins: Pins
        let changed: () -> Void

        func body(content: Content) -> some View {
            content
                .onChange(of: created) { changed() }
                .onChange(of: grouping) { changed() }
                .onChange(of: sort) { changed() }
                .onChange(of: filter) { changed() }
                .onChange(of: pins) { changed() }
        }
    }

    private var page: some View {
        VStack(alignment: .leading, spacing: 32) {
            contents
        }
        .padding(.horizontal, 32)
        .padding(.top, 12)
        .padding(.bottom, 32)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        // The cards say where they are in this space; the page says where
        // it is in the window (see `CardFrames`).
        .coordinateSpace(.named(CardFrames.space))
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
            cards.origin = $0.origin
            // The origin moves with every step of a scroll; the edge does not.
            if pageRight != $0.maxX { pageRight = $0.maxX }
        }
    }

    @ViewBuilder private var contents: some View {
        if listedFolder == nil || listedFolder == folder {
            grid
        }
    }

    @ViewBuilder private var grid: some View {
        let folders = visibleFolders
        let arranged = arrangedNotes
        let groups = arranged.groups
        // Both grids stay in place, empty or not: a card arriving in a
        // grid that arrives with it does not grow in, so the first note or
        // folder in an empty folder would just appear.
        VStack(alignment: .leading, spacing: 0) {
            // The pinned notes of this folder, above everything else.
            if let pinned = arranged.pinned {
                noteGroup(pinned)
                    .padding(.bottom, folders.isEmpty && groups.isEmpty ? 0 : 32)
            }
            folderGrid(folders)
            noteGrids(groups)
                .padding(.top, folders.isEmpty || groups.isEmpty ? 0 : 32)
        }
        if loaded, groups.isEmpty, arranged.pinned == nil, folders.isEmpty || filter != .all {
            // A filter left on says so, rather than leave the folder
            // looking empty.
            Text(isFiltering ? "Nothing matches “\(query.trimmingCharacters(in: .whitespaces))”." : filter.emptyMessage)
                .foregroundStyle(LibraryPalette.secondaryLabel)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, folders.isEmpty ? 120 : 8)
        }
    }

    private func folderGrid(_ folders: [FolderListing.Folder]) -> some View {
            LazyVGrid(columns: folderColumns, alignment: .leading, spacing: 18) {
                ForEach(folders) { item in
                    FolderCard(folder: item, selected: selection.contains(item.url) || dropTarget == item.url)
                        .background(FolderCard.shadow)
                        // A drag held over a folder lifts it, as a hover does.
                        .scaleEffect(dropTarget == item.url ? 1.04 : 1)
                        .opacity(hiddenItems.contains(item.url) ? Self.hiddenOpacity : 1)
                        .modifier(CardClick(hover: { if $0 { ListingCache.prefetch(item.url, showsHidden: showsHidden) } }) { click(item.url) { go(to: item.url) } })
                        .modifier(FolderDrop(folder: item.url, targeted: dropBinding(item.url)) { dropped() })
                        // A middle click opens the folder in a new tab behind, as a link in a browser.
                        .overlay(MiddleClick { navigation.openTab(item.url, behind: true) })
                        .modifier(CardFrame(url: item.url, frames: cards))
                        .modifier(Lift(id: item.url, space: liftSpace, active: inFlight.contains(item.url)))
                        .transition(inFlight.contains(item.url) ? .identity : Self.cardTransition)
                }
            }
    }

    @ViewBuilder private func noteGrids(_ groups: [NoteGroup]) -> some View {
        if groups.count <= 1, groups.first?.title.isEmpty ?? true {
            // Ungrouped: one grid straight in the page; a grid inside the
            // groups' loop dropped the cards' grow-in.
            items(groups.first?.notes ?? [])
        } else {
            VStack(alignment: .leading, spacing: 32) {
                ForEach(groups) { group in noteGroup(group) }
            }
        }
    }

    /// A heading over its cards.
    private func noteGroup(_ group: NoteGroup) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            NoteGroupHeading(group: group)
            items(group.notes)
        }
    }

    /// Notes as cards, then pictures and videos as square tiles in a
    /// tighter grid of their own: tall cards and squares in one grid would
    /// leave ragged rows.
    @ViewBuilder private func items(_ all: [FolderListing.Note]) -> some View {
        let media = all.filter { LibraryKind.isMedia($0.url) }
        let notes = media.isEmpty ? all : all.filter { !LibraryKind.isMedia($0.url) }
        VStack(alignment: .leading, spacing: notes.isEmpty || media.isEmpty ? 0 : 24) {
            LazyVGrid(columns: noteColumns, alignment: .leading, spacing: 18) {
                ForEach(notes) { item in noteCard(item) }
            }
            if !media.isEmpty {
                MediaGrid(
                    items: media, selection: selection, dimmed: hiddenItems, frames: cards,
                    pick: pickMedia, open: openNote, hover: { hover($0, $1) }
                )
            }
        }
    }

    private func noteCard(_ item: FolderListing.Note) -> some View {
        LibraryCardTile(note: item, selected: selection.contains(item.url))
            .modifier(NoteShadow())
            .opacity(hiddenItems.contains(item.url) ? Self.hiddenOpacity : 1)
            .modifier(CardClick(hover: { hover(item.url, $0) }) {
                // A PDF opens in another app, so it is picked first and
                // opened by a second click, as a tile is; a note opens.
                if LibraryKind.of(item.url) == .pdf { clickOutside(item.url) } else { click(item.url) { openNote(item.url) } }
            })
            .modifier(CardFrame(url: item.url, frames: cards))
            .modifier(Lift(id: item.url, space: liftSpace, active: inFlight.contains(item.url)))
            .transition(inFlight.contains(item.url) ? .identity : Self.cardTransition)
    }

    // MARK: Drag and drop

    /// Lifts the card, and the others picked with it when it is picked,
    /// out of the grid: the grid closes up behind them and they follow
    /// the pointer, the grabbed card under it as it was grabbed.
    private func pickUp(_ url: URL, frame: CGRect, at point: CGPoint) {
        let urls = selection.contains(url)
            ? [url] + selection.filter { $0 != url }.sorted { $0.path < $1.path }
            : [url]
        hovered = nil
        // First, without animation, the cards' leaving is made a flight
        // rather than a shrink; then they leave.
        inFlight.formUnion(urls)
        let sizes = Dictionary(uniqueKeysWithValues: urls.map { ($0, cards[$0]?.size ?? frame.size) })
        let grab = CGSize(width: point.x - frame.midX, height: point.y - frame.midY)
        DispatchQueue.main.async {
            guard dragMode == .cards else { return }
            withAnimation(Self.lift) {
                carried = CarriedCards(urls: urls, sizes: sizes, grab: grab, point: point)
            }
        }
    }

    private func carry(to point: CGPoint) {
        // Out of the window, the cards become a drag of their files.
        if carried != nil, let window = navigation.window, LibraryDrag.pointerLeft(window), handOff(from: window) { return }
        carried?.point = point
        let over = cards.rects.first { url, rect in
            rect.contains(point) && listing.folders.contains { $0.url == url } && carried?.urls.contains(url) != true
        }?.key
        let tab = over == nil ? LibraryDrag.shared.tabFrames.first { $0.value.contains(point) }?.key : nil
        if over != dropTarget || tab != dropTab {
            withAnimation(.spring(duration: 0.22, bounce: 0.2)) {
                dropTarget = over
                dropTab = tab
            }
        }
    }

    /// Gives the carried cards to the system to drag, and lets them back
    /// into the grid: they stay in their folder until a drop moves them,
    /// when the folder's watcher takes them off the page.
    private func handOff(from window: NSWindow) -> Bool {
        guard let carried else { return false }
        var pictures: [URL: NSImage] = [:]
        for url in carried.urls {
            let size = carried.sizes[url] ?? .zero
            let renderer = ImageRenderer(
                content: carriedCard(url).frame(width: size.width, height: size.height).environment(\.colorScheme, colorScheme)
            )
            renderer.scale = window.backingScaleFactor
            pictures[url] = renderer.nsImage
        }
        let began = LibraryDrag.shared.handOff(carried, pictures: pictures, from: window) {
            // The mouse came up in the system's drag, not in the gesture.
            dragMode = nil
            dragEnded = Date()
            Task { await reload() }
        }
        guard began else { return false }
        dragMode = .ignored
        withAnimation(.spring(duration: 0.22, bounce: 0.2)) {
            dropTarget = nil
            dropTab = nil
        }
        withAnimation(Self.lift) { self.carried = nil }
        settle(carried.urls)
        return true
    }

    /// Over a folder or a tab, the cards sink into it and move there;
    /// anywhere else they fly back to their places.
    private func letGo() {
        guard let carried else {
            inFlight.removeAll()
            return
        }
        let tabFolder = dropTab.flatMap { id in navigation.tabs.first { $0.id == id }?.folder }
        let target = dropTarget ?? tabFolder
        let targetFrame = dropTarget.flatMap { cards[$0] } ?? dropTab.flatMap { LibraryDrag.shared.tabFrames[$0] }
        guard let target, let targetFrame else {
            withAnimation(Self.lift) { self.carried = nil }
            settle(carried.urls)
            return
        }
        withAnimation(.easeIn(duration: 0.2)) {
            self.carried?.sinking = CGPoint(x: targetFrame.midX, y: targetFrame.midY)
            dropTarget = nil
            dropTab = nil
        }
        let moving = LibraryDrag.movable(carried.urls, into: target)
        selection.subtract(carried.urls)
        Task {
            await Task.detached { for url in moving { try? NoteFile.move(url, into: target) } }.value
            await reload()
            // Any that could not go come back into the grid.
            withAnimation(Self.lift) { self.carried = nil }
            settle(carried.urls)
        }
    }

    /// Once the cards have landed, they grow and shrink again as cards do.
    private func settle(_ urls: [URL]) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            if carried == nil { inFlight.subtract(urls) }
        }
    }

    static let lift = Animation.spring(duration: 0.32, bounce: 0.18)

    /// The carried cards over everything, the grabbed one on top and the
    /// rest fanned a little behind it.
    private var carriedLayer: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            if let carried {
                ForEach(Array(carried.urls.enumerated().reversed()), id: \.element) { index, url in
                    let size = carried.sizes[url] ?? .zero
                    let fan = CGFloat(min(index, 3))
                    carriedCard(url)
                        .frame(width: size.width, height: size.height)
                        .matchedGeometryEffect(id: url, in: liftSpace)
                        .rotationEffect(.degrees(index == 0 ? 0 : (index % 2 == 1 ? -3 : 3)))
                        .shadow(color: .black.opacity(carried.sinking == nil ? 0.16 : 0), radius: 18, y: 12)
                        .scaleEffect(carried.sinking == nil ? 1.04 : 0.12)
                        .opacity(carried.sinking == nil ? 1 : 0)
                        .position(carried.sinking ?? CGPoint(
                            x: carried.point.x - carried.grab.width + fan * 4,
                            y: carried.point.y - carried.grab.height + fan * 4
                        ))
                        .transition(.identity)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    @ViewBuilder private func carriedCard(_ url: URL) -> some View {
        if let folder = listing.folders.first(where: { $0.url == url }) {
            FolderCard(folder: folder).background(FolderCard.shadow)
        } else if let note = listing.notes.first(where: { $0.url == url }) {
            if LibraryKind.isMedia(url) {
                LibraryCardTile(note: note, selected: false).shadow(color: .black.opacity(0.12), radius: 6, y: 3)
            } else {
                LibraryCardTile(note: note, selected: false).modifier(NoteShadow())
            }
        }
    }

    private func dropBinding(_ url: URL) -> Binding<Bool> {
        Binding(
            get: { dropTarget == url },
            set: { over in
                if over { dropTarget = url } else if dropTarget == url { dropTarget = nil }
            }
        )
    }

    /// After a drop: what was picked has gone, and the grid closes up.
    private func dropped() {
        deselect()
        Task { await reload() }
    }

    // MARK: Grouping and search

    private var isFiltering: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    private var visibleFolders: [FolderListing.Folder] {
        guard listedFolder == nil || listedFolder == folder else { return [] }
        let away = Set(carried?.urls ?? [])
        return listing.folders.filter { !away.contains($0.url) && LibraryOrganize.matches(query, name: $0.name) }
    }

    private var visibleNotes: [FolderListing.Note] {
        guard listedFolder == nil || listedFolder == folder else { return [] }
        let away = Set(carried?.urls ?? [])
        let filter = filter
        return listing.notes.filter {
            !away.contains($0.url) && filter.admits($0.url)
                && LibraryOrganize.matches(query, name: $0.url.lastPathComponent, title: $0.title)
        }
    }

    private var grouping: LibraryGrouping { LibraryGrouping(storage: groupingStorage) }
    private var sort: LibrarySort { LibrarySort(storage: sortStorage) }
    private var filter: LibraryFilter { LibraryFilter(storage: filterStorage) }
    /// Whether the folder has pictures or videos, for Group by Kind.
    private var hasMedia: Bool { listing.notes.contains { LibraryKind.isOutside($0.url) } }

    /// The notes as the page draws them: the pinned ones in a group of
    /// their own, then the rest in their groups, all in the sort chosen.
    private var arrangedNotes: (pinned: NoteGroup?, groups: [NoteGroup]) {
        // Sorting and grouping a large folder takes tens of milliseconds,
        // and the page is redrawn for every hover, pick and scroll phase:
        // the arrangement is kept until something it is made from changes.
        let key = ArrangementMemo.Key(
            notes: listing.notes, shown: listedFolder == nil || listedFolder == folder,
            away: Set(carried?.urls ?? []), query: query, filter: filter, sort: sort, grouping: grouping,
            properties: properties, created: created, pins: pinStore.pins
        )
        if memo.key == key { return memo.value }
        var grouping = grouping
        // A property no note here has groups nothing; show the plain list.
        if case .property(let key) = grouping, !properties.values.contains(where: { $0[key] != nil }) { grouping = .none }
        let sorted = LibraryOrganize.sorted(visibleNotes, by: sort, created: created)
        let pins = pinStore.pins
        let split = LibraryOrganize.split(sorted) { pins.contains($0) }
        let groups = LibraryOrganize.groups(split.rest, by: grouping, properties: properties, created: created)
        let pinned = split.pinned.isEmpty ? nil : NoteGroup(id: "\u{0}pinned", title: "Pinned", notes: split.pinned)
        memo.key = key
        memo.value = (pinned, groups)
        return (pinned, groups)
    }

    /// Every note shown, in the order drawn.
    private var orderedNotes: [FolderListing.Note] {
        let arranged = arrangedNotes
        return (arranged.pinned?.notes ?? []) + arranged.groups.flatMap(\.notes)
    }

    /// What the creation dates are read for: these notes, when wanted.
    private struct CreatedNeed: Equatable {
        let notes: [FolderListing.Note]
        let wanted: Bool
    }

    /// Reads when the notes shown were made, off the main thread.
    private func readCreated() async {
        guard grouping == .created || sort == .created else { return }
        let notes = listing.notes.map(\.url)
        let folder = folder
        let read = await Task.detached(priority: .utility) { NoteDates.created(notes) }.value
        guard folder == self.folder, read != created else { return }
        created = read
    }

    /// Reads the frontmatter of the notes shown, off the main thread.
    private func readProperties() async {
        let notes = listing.notes.map(\.url).filter { LibraryKind.of($0) == .note }
        let folder = folder
        let read = await Task.detached(priority: .utility) {
            Dictionary(uniqueKeysWithValues: notes.map { ($0.standardizedFileURL, NoteProperties.read($0)) })
        }.value
        guard folder == self.folder, read != properties else { return }
        properties = read
    }

    private func publishContext() {
        navigation.snapshot = LibrarySnapshot(
            folders: visibleFolders,
            notes: orderedNotes,
            hidden: hiddenItems, selection: selection, hovered: hovered?.url
        )
    }

    private func hover(_ url: URL, _ on: Bool) {
        guard !scrolling, !LibraryWheel.isEasing else { return }
        if on, let frame = cards[url] {
            hovered = HoverTarget(url: url, text: url.lastPathComponent, card: frame)
        } else if hovered?.url == url {
            hovered = nil
        }
    }

    // MARK: Selection

    /// A click opens a card, as in Spatial, and lets go of anything
    /// picked. Only a ⌘-click or a ⇧-click picks or lets go of the card
    /// itself.
    /// A click on a picture, a video or a sound, as in Finder: alone it
    /// picks that tile and lets go of the rest; with ⌘ the tile joins or
    /// leaves what is picked; with ⇧ everything from the last tile
    /// clicked to this one is picked, in the order the page shows.
    private func pickMedia(_ url: URL) {
        guard Date().timeIntervalSince(dragEnded) > 0.15 else { return }
        let flags = NSEvent.modifierFlags
        if flags.contains(.shift), let anchor = pickAnchor {
            selection = LibraryOrganize.run(from: anchor, to: url, in: shownOrder) ?? [url]
        } else if flags.contains(.command) {
            if selection.contains(url) { selection.remove(url) } else { selection.insert(url) }
            pickAnchor = url
        } else {
            if selection != [url] { selection = [url] }
            pickAnchor = url
        }
    }

    /// Every card in the order the page draws them: in each group the
    /// notes, then the pictures, videos and sounds.
    private var shownOrder: [URL] {
        let arranged = arrangedNotes
        return ((arranged.pinned.map { [$0] } ?? []) + arranged.groups).flatMap { group in
            let urls = group.notes.map(\.url)
            return urls.filter { !LibraryKind.isMedia($0) } + urls.filter(LibraryKind.isMedia)
        }
    }

    /// A click on a PDF's card: picked as a tile is, and opened by a
    /// second click on the same card within a double click's time.
    private func clickOutside(_ url: URL) {
        let now = Date()
        if let last = lastOutsideClick, last.url == url, now.timeIntervalSince(last.at) < NSEvent.doubleClickInterval {
            lastOutsideClick = nil
            openNote(url)
        } else {
            lastOutsideClick = (url, now)
            pickMedia(url)
        }
    }

    private func click(_ url: URL, open: () -> Void) {
        guard Date().timeIntervalSince(dragEnded) > 0.15 else { return }
        if !NSEvent.modifierFlags.intersection([.command, .shift]).isEmpty {
            if selection.contains(url) { selection.remove(url) } else { selection.insert(url) }
        } else {
            deselect()
            open()
        }
    }

    /// The rubber band: every card it touches is picked, on top of what
    /// was picked before when ⌘ is held.
    /// A drag begun on a card carries the card; one begun on empty space
    /// draws the rubber band: every card it touches is picked, on top of
    /// what was picked before when ⌘ is held.
    private var marqueeGesture: some Gesture {
        DragGesture(minimumDistance: 5, coordinateSpace: .global)
            .onChanged { value in
                guard menu == nil else { return }
                if dragMode == nil {
                    if let (url, rect) = cards.rects.first(where: { $0.value.contains(value.startLocation) }) {
                        dragMode = .cards
                        pickUp(url, frame: rect, at: value.startLocation)
                    } else if onChrome(value.startLocation) {
                        dragMode = .ignored
                    } else {
                        dragMode = .marquee
                        let adding = !NSEvent.modifierFlags.intersection([.command, .shift]).isEmpty
                        marqueeBase = adding ? selection : []
                    }
                }
                if dragMode == .cards {
                    carry(to: value.location)
                    return
                }
                guard dragMode == .marquee else { return }
                let rect = CGRect(
                    x: min(value.startLocation.x, value.location.x), y: min(value.startLocation.y, value.location.y),
                    width: abs(value.location.x - value.startLocation.x), height: abs(value.location.y - value.startLocation.y)
                )
                marquee = rect
                let touched = cards.rects.filter { $0.value.intersects(rect) }.map(\.key)
                selection = marqueeBase.union(touched)
            }
            .onEnded { _ in
                let mode = dragMode
                dragMode = nil
                dragEnded = Date()
                if mode == .cards { letGo() }
                marquee = nil
            }
    }

    private func deselect() { selection.removeAll() }

    /// The scroller at the right edge, the toast and the tab bar take
    /// their own drags; none draws the band.
    private func onChrome(_ point: CGPoint) -> Bool {
        point.x > width - 16 || toastFrame.contains(point)
            || LibraryDrag.shared.tabFrames.values.contains { $0.insetBy(dx: -6, dy: -6).contains(point) }
    }

    /// A click on empty space lets go of what is picked. Cards and the
    /// toast answer their own clicks; a menu or a dialog that is up takes
    /// the click for itself.
    private func primaryClick(at point: CGPoint) {
        guard !selection.isEmpty, menu == nil, !renaming else { return }
        // With ⌘ or ⇧ held, the press may begin a drag that adds to it.
        guard NSEvent.modifierFlags.intersection([.command, .shift]).isEmpty else { return }
        guard !toastFrame.contains(point), !cards.rects.values.contains(where: { $0.contains(point) }) else { return }
        deselect()
    }

    private func selectAll() {
        selection = Set(visibleFolders.map(\.url) + visibleNotes.map(\.url))
    }

    /// Spatial's create and delete: a new card grows out of a point with a
    /// little spring; a deleted one shrinks to its center as it fades,
    /// quickly, and the grid closes up behind it.
    static let cardTransition = AnyTransition.asymmetric(
        insertion: .scale(scale: 0.05).combined(with: .opacity)
            .animation(.spring(duration: 0.3, bounce: 0.22)),
        removal: .scale(scale: 0.05).combined(with: .opacity)
            .animation(.timingCurve(0.4, 0, 0.7, 1, duration: 0.18))
    )

    /// To the Trash, so it can be put back, and off the grid at once
    /// rather than when the folder watcher next hears of it.
    private func trash(_ urls: [URL]) {
        NSWorkspace.shared.recycle(urls) { moved, _ in
            let gone = Set(moved.keys)
            Task { @MainActor in
                guard !gone.isEmpty else { return }
                withAnimation(.spring(duration: 0.4, bounce: 0.12)) {
                    listing.folders.removeAll { gone.contains($0.url) }
                    listing.notes.removeAll { gone.contains($0.url) }
                }
                selection.subtract(gone)
                if let url = hovered?.url, gone.contains(url) { hovered = nil }
            }
        }
    }

    private func trashSelection() {
        guard !selection.isEmpty else { return }
        trash(Array(selection))
        deselect()
    }

    /// Asks where, in a folder panel that opens on the folder shown and
    /// can make a new folder, then moves what is picked there.
    private func moveSelection() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.directoryURL = folder
        panel.prompt = "Move"
        panel.message = selection.count == 1 ? "Move this item to:" : "Move \(selection.count) items to:"
        guard panel.runModal() == .OK, let destination = panel.url?.standardizedFileURL else { return }
        // Not a folder into itself or below itself, and not an item into
        // the folder it is already in, which would only renumber it.
        let moving = LibraryDrag.movable(Array(selection), into: destination)
        deselect()
        // Off the main thread: a coordinated move waits on any window
        // showing the note, and that window answers on the main thread.
        Task {
            await Task.detached { for url in moving { try? NoteFile.move(url, into: destination) } }.value
            await reload()
        }
    }

    /// Renames the one picked card, or the card a menu was opened on.
    private func beginRename(_ target: URL? = nil) {
        guard let url = target ?? selection.first else { return }
        renameTarget = url
        let isFolder = listing.folders.contains { $0.url == url }
        renameText = isFolder ? url.lastPathComponent : url.deletingPathExtension().lastPathComponent
        withAnimation(LibraryMenuLayer.wash) { renaming = true }
    }

    private func renameSelection() {
        guard let url = renameTarget else { return }
        let name = renameText.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "/", with: "-")
        guard !name.isEmpty, !name.hasPrefix(".") else { return }
        let isFolder = listing.folders.contains { $0.url == url }
        deselect()
        // Off the main thread, as a move is.
        Task {
            await Task.detached { _ = try? NoteFile.rename(url, to: name, isFolder: isFolder) }.value
            await reload()
        }
    }

    // MARK: Menu

    /// A right click closes an open menu; otherwise it opens the menu of
    /// the card under it, or of the folder shown on empty space.
    private func secondaryClick(at point: CGPoint) {
        if menu != nil {
            withAnimation(LibraryMenuLayer.wash) { menu = nil }
            return
        }
        if let url = cards.rects.first(where: { $0.value.contains(point) })?.key {
            // As in Spatial, the card asked about is picked, and stays
            // picked once the menu closes; a card already among those
            // picked keeps the rest with it.
            if !selection.contains(url) { selection = [url] }
            let isFolder = listing.folders.contains { $0.url == url }
            let several = selection.count > 1 && selection.contains(url)
            showMenu(at: point, items: several ? selectionItems : items(for: url, isFolder: isFolder))
        } else {
            showMenu(at: point, items: emptySpaceItems)
        }
    }

    private func showMenu(at point: CGPoint, items: [LibraryMenuItem]) {
        withAnimation(LibraryMenuLayer.wash) {
            menu = LibraryMenuRequest(point: point, items: items)
        }
    }

    /// The grouping's menu, under its button: its right edge on the
    /// button's; the menu turns left at the window's edge.
    private func showGroupMenu(under frame: CGRect) {
        if menu != nil {
            withAnimation(LibraryMenuLayer.wash) { menu = nil }
            return
        }
        var choices: [LibraryGrouping] = [.none, .modified, .created, .name]
        if hasMedia || grouping == .kind { choices.append(.kind) }
        choices += LibraryOrganize.groupableKeys(properties).map { .property($0) }
        let items = choices.map { choice in
            LibraryMenuItem(title: choice.title, glyph: choice.glyph, hint: choice == grouping ? "✓" : "") {
                withAnimation(LibraryMotion.itemSpring) { groupingStorage = choice.storage }
            }
        }
        showMenu(at: CGPoint(x: frame.maxX, y: frame.maxY + 4), items: items)
    }

    private func showSortMenu(under frame: CGRect) {
        if menu != nil {
            withAnimation(LibraryMenuLayer.wash) { menu = nil }
            return
        }
        let items = LibrarySort.allCases.map { choice in
            LibraryMenuItem(title: choice.title, glyph: choice.glyph, hint: choice == sort ? "✓" : "") {
                withAnimation(LibraryMotion.itemSpring) { sortStorage = choice.rawValue }
            }
        }
        showMenu(at: CGPoint(x: frame.maxX, y: frame.maxY + 4), items: items)
    }

    /// Which kinds of card show: one choice, folders always.
    private func showFilterMenu(under frame: CGRect) {
        if menu != nil {
            withAnimation(LibraryMenuLayer.wash) { menu = nil }
            return
        }
        let items = LibraryFilter.allCases.map { choice in
            LibraryMenuItem(title: choice.title, glyph: choice.glyph, hint: choice == filter ? "✓" : "") {
                withAnimation(LibraryMotion.itemSpring) { filterStorage = choice.rawValue }
            }
        }
        showMenu(at: CGPoint(x: frame.maxX, y: frame.maxY + 4), items: items)
    }

    /// Pin or Unpin for a note: the note asked about, and the other
    /// notes picked with it. Unpin when the note asked about is pinned.
    /// Pictures and videos are not pinned: Paper's pins are documents.
    private func pinItem(for url: URL) -> LibraryMenuItem {
        let notes = Set(listing.notes.map(\.url).filter { LibraryKind.of($0) == .note })
        let targets = selection.contains(url) ? selection.filter { notes.contains($0) } : [url]
        let unpin = pinStore.pins.contains(url)
        return LibraryMenuItem(title: unpin ? "Unpin" : "Pin", glyph: PinGlyph()) {
            withAnimation(LibraryMotion.itemSpring) {
                for target in targets where pinStore.pins.contains(target) == unpin { pinStore.toggle(target) }
            }
        }
    }

    private func items(for url: URL, isFolder: Bool) -> [LibraryMenuItem] {
        let media = !isFolder && LibraryKind.isOutside(url)
        var second: [LibraryMenuItem] = []
        if isFolder {
            second = [LibraryMenuItem(title: "Open in New Tab", glyph: OpenGlyph()) { navigation.openTab(url) }]
        } else if media {
            // The click opens the file's own app; Quick Look is here.
            second = [LibraryMenuItem(title: "Quick Look", glyph: EyeGlyph()) { preview(url) }]
        } else {
            second = [pinItem(for: url)]
        }
        return [
            LibraryMenuItem(title: "Open", glyph: OpenGlyph()) {
                isFolder ? go(to: url) : openNote(url)
            },
        ] + second + [
            LibraryMenuItem(title: "Reveal in Finder", glyph: RevealGlyph()) {
                NSWorkspace.shared.activateFileViewerSelecting([url])
            },
            LibraryMenuItem(title: "Rename", glyph: PencilGlyph()) { beginRename(url) },
            LibraryMenuItem(title: "Copy Path", glyph: CopyGlyph()) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(url.path, forType: .string)
            },
            LibraryMenuItem(title: "Move to Trash", glyph: TrashGlyph()) {
                // Recoverable; the folder watcher takes the card away.
                trash([url])
            },
        ]
    }

    /// The menu on one of several picked cards: what can be done to all
    /// of them. Rename and Quick Look are for one card and are left out.
    private var selectionItems: [LibraryMenuItem] {
        let shown = visibleFolders.map(\.url) + orderedNotes.map(\.url)
        let picked = shown.filter { selection.contains($0) }
        let folders = Set(listing.folders.map(\.url))
        return [
            LibraryMenuItem(title: "Open", glyph: OpenGlyph()) {
                for url in picked { folders.contains(url) ? navigation.openTab(url) : openNote(url) }
            },
            LibraryMenuItem(title: "New Folder with Selection", glyph: FolderGlyph(), hint: "⌘G", badged: true) { groupSelection() },
            LibraryMenuItem(title: "Move to…", glyph: FolderGlyph()) { moveSelection() },
            LibraryMenuItem(title: "Reveal in Finder", glyph: RevealGlyph()) {
                NSWorkspace.shared.activateFileViewerSelecting(picked)
            },
            LibraryMenuItem(title: "Copy Paths", glyph: CopyGlyph()) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(picked.map(\.path).joined(separator: "\n"), forType: .string)
            },
            LibraryMenuItem(title: "Move \(picked.count) Items to Trash", glyph: TrashGlyph()) { trashSelection() },
        ]
    }

    private var emptySpaceItems: [LibraryMenuItem] {
        [
            LibraryMenuItem(title: "New Note", glyph: ComposeGlyph()) { newNote() },
            LibraryMenuItem(title: "New Folder", glyph: FolderGlyph(), badged: true) { newFolder() },
            LibraryMenuItem(title: "Reveal in Finder", glyph: RevealGlyph()) {
                NSWorkspace.shared.activateFileViewerSelecting([folder])
            },
            LibraryMenuItem(
                title: showsHidden ? "Hide Hidden Items" : "Show Hidden Items", glyph: EyeGlyph(), hint: "⇧⌘."
            ) { showsHidden.toggle() },
        ]
    }

    /// An empty `Untitled.md`, numbered when the name is taken, left
    /// closed: it shows in the grid first, and a click opens it. Once it
    /// has a title it takes its name from it (NoteNaming).
    private func newNote() {
        let url = LibraryNames.unused("Untitled", extension: "md", in: folder)
        guard FileManager.default.createFile(atPath: url.path, contents: Data()) else { return }
        // The card grows into the grid; a click opens it.
        Task { await reload() }
    }

    /// `Untitled Folder`, numbered when taken, as Finder names one.
    /// ⌘G: a new folder here holding everything picked, as Finder's New
    /// Folder with Selection, then its name asked for.
    private func groupSelection() {
        guard !selection.isEmpty else { return }
        let made = LibraryNames.unused("Untitled Folder", extension: "", in: folder)
        guard (try? FileManager.default.createDirectory(at: made, withIntermediateDirectories: false)) != nil else { return }
        let moving = LibraryDrag.movable(Array(selection), into: made)
        deselect()
        // Off the main thread, as any move is.
        Task {
            await Task.detached { for url in moving { try? NoteFile.move(url, into: made) } }.value
            await reload()
            beginRename(listing.folders.first { $0.url.standardizedFileURL == made.standardizedFileURL }?.url ?? made)
        }
    }

    private func newFolder() {
        let url = LibraryNames.unused("Untitled Folder", extension: "", in: folder)
        guard (try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)) != nil else { return }
        // Its name is asked for at once; Esc leaves it `Untitled Folder`.
        Task {
            await reload()
            beginRename(listing.folders.first { $0.url.standardizedFileURL == url.standardizedFileURL }?.url ?? url)
        }
    }

    /// Hidden items show faintly, as a hint that they are usually away.
    private static let hiddenOpacity: Double = 0.4

    /// ⌘↑ to the enclosing folder, ⌘[ back and ⌘] forward, as in Finder,
    /// and the library's other keys. The buttons are hidden; only their
    /// keys act, and none while a menu or the rename dialog is up.
    private var keyCommands: some View {
        ZStack {
            Button("Show Hidden Items") { showsHidden.toggle() }
                .keyboardShortcut(".", modifiers: [.command, .shift])
            Button("Enclosing Folder") { goUp() }
                .keyboardShortcut(.upArrow, modifiers: .command)
            Button("Back") { goBack() }
                .keyboardShortcut("[", modifiers: .command)
            Button("Forward") { goForward() }
                .keyboardShortcut("]", modifiers: .command)
            Button("Select All") { if idle { selectAll() } }
                .keyboardShortcut("a", modifiers: .command)
            // Escape lets go of what is picked; with nothing picked it
            // steps back, as ⌃T does, after vim's tag stack.
            Button("Deselect or Back") { if idle { selection.isEmpty ? stepBack() : deselect() } }
                .keyboardShortcut(.escape, modifiers: [])
            // ⌘N here makes a blank note in the folder shown, which grows
            // into the grid, newest first, ready to click into. Elsewhere
            // ⌘N is File ▸ New as before.
            Button("New Note Here") { newNote() }
                .keyboardShortcut("n", modifiers: .command)
            Button("New Tab") { navigation.openTab() }
                .keyboardShortcut("t", modifiers: .command)
            // ⌘W closes the tab in front, and the window with its last.
            Button("Close Tab") { if !navigation.closeTab() { navigation.window?.performClose(nil) } }
                .keyboardShortcut("w", modifiers: .command)
            Button("Next Tab") { navigation.showNextTab(1) }
                .keyboardShortcut("]", modifiers: [.command, .shift])
            Button("Previous Tab") { navigation.showNextTab(-1) }
                .keyboardShortcut("[", modifiers: [.command, .shift])
            ForEach(1..<10) { number in
                Button("Tab \(number)") { navigation.showTab(number - 1) }
                    .keyboardShortcut(KeyEquivalent(Character("\(number)")), modifiers: .command)
            }
            Button("Step Back") { stepBack() }
                .keyboardShortcut("t", modifiers: .control)
            Button("Move to Trash") { if idle { trashSelection() } }
                .keyboardShortcut(.delete, modifiers: .command)
            // Delete alone does the same: to the Trash, so it can be put
            // back, never removed outright.
            Button("Delete") { if idle { trashSelection() } }
                .keyboardShortcut(.delete, modifiers: [])
            // Vim's: G to the foot of the page, gg to its top.
            Button("Bottom") { if idle { withAnimation(.easeOut(duration: 0.2)) { scrollPosition.scrollTo(edge: .bottom) } } }
                .keyboardShortcut("g", modifiers: .shift)
            Button("Top") {
                guard idle else { return }
                if Date().timeIntervalSince(lastG) < 0.6 {
                    lastG = .distantPast
                    withAnimation(.easeOut(duration: 0.2)) { scrollPosition.scrollTo(edge: .top) }
                } else {
                    lastG = Date()
                }
            }
            .keyboardShortcut("g", modifiers: [])
            Button("Quick Look") { if idle { quickLook() } }
                .keyboardShortcut(.space, modifiers: [])
            // ⌘C and ⌘V, as in Finder: the picked files go to the
            // clipboard as files, and files on it are copied in here.
            Button("Copy") { if idle { copySelection() } }
                .keyboardShortcut("c", modifiers: .command)
            Button("Paste") { if idle { pasteFiles() } }
                .keyboardShortcut("v", modifiers: .command)
            Button("New Folder with Selection") { if idle { groupSelection() } }
                .keyboardShortcut("g", modifiers: .command)
        }
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// No menu and no dialog up: the grid's keys may act.
    private var idle: Bool { menu == nil && !renaming }

    // MARK: Navigation

    private func go(to target: URL) { navigation.go(to: target) }
    private func goUp() { navigation.goUp() }
    /// Back to the folder this one was reached from, or, with no history
    /// (a folder opened deep, or the way back already taken), up to its
    /// parent; never above the folder opened.
    private func stepBack() {
        guard menu == nil, !renaming else { return }
        navigation.canGoBack ? navigation.goBack() : navigation.goUp()
    }
    private func goBack() { navigation.goBack() }
    private func goForward() { navigation.goForward() }

    /// Opens a note in its own window; a picture, a video or a sound in
    /// its own app, Preview or QuickTime unless another is set for it, as
    /// a double click in Finder does. Space is Quick Look, as there.
    private func openNote(_ url: URL) {
        guard LibraryKind.isOutside(url) else {
            LibraryOpening.open([url])
            return
        }
        NSWorkspace.shared.open(url)
    }

    /// Shows a picture, a video or a sound in Quick Look, with the
    /// folder's others a step away.
    private func preview(_ url: URL) {
        let media = orderedNotes.map(\.url).filter(LibraryKind.isOutside)
        let cards = cards, navigation = navigation
        LibraryPreview.shared.show(url, among: media) { item in
            // Only a tile in sight below the toolbar: the panel fades for
            // one scrolled away, and does not fly to a place off the page.
            guard let rect = cards[item], let window = navigation.window, let content = window.contentView else { return .zero }
            let seen = CGRect(x: 0, y: 52, width: content.bounds.width, height: content.bounds.height - 52)
            return rect.intersects(seen) ? screenRect(rect, in: window) : .zero
        }
    }

    /// The picked cards' files on the clipboard, in the order shown, as
    /// Finder puts them: another app pastes a picture as the picture, and
    /// Finder or a library pastes the files.
    private func copySelection() {
        let shown = visibleFolders.map(\.url) + orderedNotes.map(\.url)
        let urls = shown.filter { selection.contains($0) }
        guard !urls.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects(urls.map { $0 as NSURL })
    }

    /// Copies the files on the clipboard into the folder shown, numbering
    /// a name already taken; the originals stay where they are.
    private func pasteFiles() {
        let urls = NSPasteboard.general.readObjects(
            forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]
        ) as? [URL] ?? []
        guard !urls.isEmpty else { return }
        let folder = folder
        Task {
            await Task.detached { LibraryDrag.copy(urls, into: folder) }.value
            await reload()
        }
    }

    /// Space, as in Finder: the picked picture or video in Quick Look, or
    /// the panel away again.
    private func quickLook() {
        if LibraryPreview.shared.isShowing {
            LibraryPreview.shared.close()
            return
        }
        let shown = orderedNotes.map(\.url)
        guard let url = shown.first(where: { selection.contains($0) && LibraryKind.isOutside($0) })
            ?? (hovered.map(\.url).flatMap { LibraryKind.isOutside($0) ? $0 : nil })
        else { return }
        preview(url)
    }

    // MARK: Loading

    /// Reads the folder and shows what changed. A change in the folder
    /// shown animates; arriving in a folder does not, and shows the
    /// folder as last read at once while it is read again, so moving in
    /// and out never waits on the disk or on hundreds of cards animating.
    private func reload(arriving: Bool = false) async {
        let folder = folder
        let showsHidden = showsHidden
        if arriving {
            if let known = ListingCache.get(folder, showsHidden: showsHidden) {
                show(known, animated: false)
                listedFolder = folder
            }
        }
        let fresh = await ListingCache.read(folder, showsHidden: showsHidden)
        guard folder == self.folder, showsHidden == self.showsHidden else { return }
        // An untitled note that has been given a title takes its name;
        // the folder watcher then reads the folder again.
        let untitled = fresh.listing.notes.filter { NoteNaming.isUntitled($0.url) }
        // One rename at a time per note: reloads come in bursts, and two
        // passes over the same note would race to the same new name.
        let naming = untitled.map(\.url).filter { !Self.naming.contains($0) }
        if !naming.isEmpty {
            Self.naming.formUnion(naming)
            Task.detached {
                NoteNaming.nameFromTitles(naming)
                await MainActor.run { Self.naming.subtract(naming) }
            }
        }
        show(fresh, animated: loaded && !arriving && listedFolder == folder)
        listedFolder = folder
        loaded = true
    }

    /// Untitled notes being named from their titles now.
    private static var naming = Set<URL>()

    private func show(_ entry: ListingCache.Entry, animated: Bool) {
        guard entry.listing.folders != listing.folders || entry.listing.notes != listing.notes
                || entry.hidden != hiddenItems else { return }
        var transaction = Transaction(animation: animated ? LibraryMotion.itemSpring : nil)
        transaction.disablesAnimations = !animated
        withTransaction(transaction) {
            listing = entry.listing
            hiddenItems = entry.hidden
        }
        // Cards moved away (by Finder, or another window) are no longer
        // picked.
        let shown = Set(entry.listing.folders.map(\.url) + entry.listing.notes.map(\.url))
        if !selection.isSubset(of: shown) { selection.formIntersection(shown) }
        if let url = hovered?.url, !shown.contains(url) { hovered = nil }
    }

    private func watch() {
        watcher?.cancel()
        watcher = FolderWatcher(folder: folder) {
            Task { await reload() }
        }
    }
}

/// A card for whatever the item is: a note's miniature, or a picture's or a
/// video's thumbnail.
private struct LibraryCardTile: View {
    let note: FolderListing.Note
    let selected: Bool

    var body: some View {
        switch LibraryKind.of(note.url) {
        case .image: LibraryMediaTile(item: note, kind: .image, selected: selected)
        case .video: LibraryMediaTile(item: note, kind: .video, selected: selected)
        case .audio: LibraryMediaTile(item: note, kind: .audio, selected: selected)
        case .pdf: LibraryPDFTile(item: note, selected: selected)
        default: LibraryNoteTile(note: note, selected: selected)
        }
    }
}

/// A note's card with its miniature, drawn when the card first shows and
/// again whenever the note or the appearance changes.
private struct LibraryNoteTile: View {
    let note: FolderListing.Note
    let selected: Bool
    @Environment(\.colorScheme) private var colorScheme
    @State private var miniature: NSImage?

    init(note: FolderListing.Note, selected: Bool) {
        self.note = note
        self.selected = selected
    }

    /// A miniature already drawn shows from the first frame.
    private var shown: NSImage? {
        miniature ?? NoteMiniature.cached(NoteMiniature.key(for: note.url, modified: note.modified, dark: colorScheme == .dark))
    }

    var body: some View {
        NoteCard(note: note, selected: selected, miniature: shown.map { Image(nsImage: $0) })
            .task(id: NoteMiniature.key(for: note.url, modified: note.modified, dark: colorScheme == .dark)) {
                let key = NoteMiniature.key(for: note.url, modified: note.modified, dark: colorScheme == .dark)
                if let cached = NoteMiniature.cached(key) {
                    miniature = cached
                    return
                }
                // A card flung past is never drawn; the rest take turns,
                // with room between them for the scroll to draw.
                try? await Task.sleep(for: .milliseconds(70))
                guard !Task.isCancelled else { return }
                await NoteMiniature.turn()
                guard !Task.isCancelled else { return }
                miniature = NoteMiniature.image(
                    for: note.url, modified: note.modified, dark: colorScheme == .dark,
                    background: NSColor(LibraryPalette.card)
                )
            }
    }
}

/// A card answers one click, as in Spatial: it opens. It grows a little
/// under the pointer and gives a little while pressed, so both the hover
/// and the click show before anything opens.
private struct CardClick: ViewModifier {
    /// Told when the pointer comes onto the card and leaves it, so the
    /// library can show the card's name under it.
    var hover: ((Bool) -> Void)?
    let open: () -> Void
    @State private var hovering = false
    @Environment(\.libraryScrolling) private var scrolling

    init(hover: ((Bool) -> Void)? = nil, open: @escaping () -> Void) {
        self.hover = hover
        self.open = open
    }

    func body(content: Content) -> some View {
        Button(action: open) { content }
            .buttonStyle(PressStyle(hovering: hovering))
            .onHover { over in
                // A card scrolled under the pointer does not grow; one
                // grown when the scroll began settles back.
                guard !(scrolling || LibraryWheel.isEasing) || !over else { return }
                hovering = over
                hover?(over)
            }
            .onChange(of: scrolling) { if scrolling, hovering { hovering = false } }
            // A button would otherwise bring back the system's arrow.
            .pointerStyle(LibraryPointer.style)
            // The grown card draws over its neighbors.
            .zIndex(hovering ? 1 : 0)
    }

    private struct PressStyle: ButtonStyle {
        let hovering: Bool

        func makeBody(configuration: ButtonStyleConfiguration) -> some View {
            configuration.label
                .scaleEffect(configuration.isPressed ? 0.985 : (hovering ? 1.027 : 1))
                .animation(.spring(duration: 0.3, bounce: 0.25), value: hovering)
                .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
                .contentShape(Rectangle())
        }
    }
}

/// Ties a card in the grid to the same card carried by a drag, so it flies
/// between the two. Only on cards a drag has hold of: on every card it
/// made SwiftUI work out every visible card's place on each frame of a
/// scroll, for a flight that almost never happens.
private struct Lift: ViewModifier {
    let id: URL
    let space: Namespace.ID
    let active: Bool

    func body(content: Content) -> some View {
        if active {
            content.matchedGeometryEffect(id: id, in: space)
        } else {
            content
        }
    }
}

extension EnvironmentValues {
    /// Whether the library's grid is scrolling now.
    @Entry var libraryScrolling = false
}

/// Where the cards are. Each card reports its frame in the page; the
/// page reports, once, where it is in the window; a card's frame in the
/// window is the two together, worked out when asked for.
@MainActor
final class CardFrames {
    static let space = "libraryPage"
    /// Each card on the page, in the page's space.
    var local: [URL: CGRect] = [:]
    /// The page's top left in the window's content.
    var origin = CGPoint.zero

    /// Each card in the window's content, from its top left.
    var rects: [URL: CGRect] { local.mapValues { $0.offsetBy(dx: origin.x, dy: origin.y) } }

    subscript(url: URL) -> CGRect? { local[url]?.offsetBy(dx: origin.x, dy: origin.y) }
}

private struct CardFrame: ViewModifier {
    let url: URL
    let frames: CardFrames

    func body(content: Content) -> some View {
        content
            // In the page's own space, where a card stays put while the
            // page scrolls: in the window's space every card on screen
            // moved on every frame of a scroll, and SwiftUI ran each one's
            // report, which cost more than drawing the frame.
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(CardFrames.space)) } action: { frames.local[url] = $0 }
            .onDisappear { frames.local[url] = nil }
    }
}

/// The page's arrangement as last worked out. A class, so keeping it does
/// not itself redraw the page.
@MainActor
private final class ArrangementMemo {
    struct Key: Equatable {
        let notes: [FolderListing.Note]
        let shown: Bool
        let away: Set<URL>
        let query: String
        let filter: LibraryFilter
        let sort: LibrarySort
        let grouping: LibraryGrouping
        let properties: [URL: [String: String]]
        let created: [URL: Date]
        let pins: Pins
    }
    var key: Key?
    var value: (pinned: NoteGroup?, groups: [NoteGroup]) = (nil, [])
}
