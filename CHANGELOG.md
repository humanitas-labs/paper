# Changelog

## Unreleased

- Agent apps are told what is in view. A library window's context now lists the cards on screen, with any that are picked or under the pointer, and no longer the whole folder: `folders` and `notes` on the list still count everything, and `truncated` with `rows` set to `in view` says the rows are a part. Paper's line counts each kind for what it is, `2 notes, 1 image, 5 folders`, where a picture used to count as a note; with several cards picked it reads `3 images selected` when they are of a kind and `4 items selected` when they are mixed; and the list carries `images`, `videos` and `audio` counts beside `notes`. A folder of hundreds used to send hundreds of rows, most of them cut by the host.

- Pictures, videos and audio in the library. A folder's images and videos now show in its library window, under the notes of each group, as square tiles in a close grid, as Photos draws them; a video's tile carries its length. An audio file is a gray tile with its name, a waveform and its length. A click picks a tile and a double click opens the file in its own app, Preview or QuickTime Player unless you have set another, as in Finder. ⌘-click adds a tile to what is picked or takes it away, and ⇧-click picks every tile from the last one clicked to this one. Space shows a tile that is picked or under the pointer in Quick Look, where a picture shows whole and a video plays, with ← → across the folder's other pictures and videos. They sort, group, drag, rename and go to the Trash as notes do, and a tile's menu has Quick Look. A third button at the top right, Filter, shows All, Notes, Images, Videos or Audio; the choice holds for every library window, and the button fills while a filter is on. Group gains Kind. Folder cards count their pictures and videos. The Group and Filter buttons are now the system's symbols, and all three sit on small pills so they read over pictures. A mouse wheel now glides the page to where it is going, as in Canvas, where it used to step; a trackpad scrolls as before. A picked card, of any kind, now wears a white ring that grows in from its edge, where notes and folders wore the system's blue. ⌘G makes a new folder of the cards picked and asks its name, as Finder's New Folder with Selection does. A picture, video or audio tile now arrives and leaves as a note does: a new one grows out of a point, one sent to the Trash shrinks as it fades, and the tiles after it glide to close the gap. PDFs show in the library: a folder's PDFs are page cards among its notes, each with its first page and a small `PDF · 12 pages` pill; a click picks one, a double click opens it in Preview or the app you have set, and Space shows it in Quick Look. Filter and Group by Kind gain PDFs, folder cards count them, and Paper's line in agent apps reads `24 notes, 3 PDFs, 5 folders`. An empty note's card is blank, where it showed the file's name, and no card shows its title for the moment before its page is drawn. New Folder asks for the folder's name at once. Renaming a card no longer opens the system's alert: the page dims and one wide field in large type grows in the middle of the window; Return keeps the name, and Esc or a click on the page leaves the old one. A right click on one of several picked cards now shows a menu for all of them: Open, New Folder with Selection, Move to…, Reveal in Finder, Copy Paths and Move to Trash, where it showed the one card's menu. ⌘C puts the picked cards' files on the clipboard, as Finder does, and ⌘V copies files on the clipboard into the folder shown. `G` scrolls to the foot of the page and `gg` to its top. A library window can no longer be made narrower than its toolbar: 600 points. Scrolling a large folder is much smoother: the picture grid is drawn by AppKit as one view with a layer for each tile near what is in sight, as Photos draws its own, the page's arrangement is kept between redraws, thumbnails are scaled off the main thread and kept on disk, with a tiny one of each held in memory so a tile is never empty once its folder has been seen, and cards do not grow under a still pointer while the grid scrolls. PDFs and other files are still not shown, and pictures, videos and audio cannot be pinned.

- Drag cards from one library window to another. A card carried past the edge of its window, or onto a window lying over it, becomes an ordinary drag of its file, with the cards picked along with it: drop it on another library window's page, on a folder card or on a tab there and the files move into that folder; drop it on Finder, the Dock or another app and they take it as any dragged file. Let go over nothing and it flies back. Tabs now take files dragged in from Finder as well.

- Group, sort and pin in the library. Two buttons at the top right of a library window choose how its notes are arranged: Group gathers them under headings by date modified, date created, name, or any frontmatter property the folder's notes use; Sort orders them, inside each group, by date modified, date created or name. Both choices hold for every library window and across launches. A note's menu has Pin and Unpin, for the note and any notes picked with it: pinned notes sit in a Pinned row above everything else in their folder. They are the same pins as File ▸ Pin Document, so they show in the menu bar item too. Date created is the file system's, which a clone or a sync resets. The folder's name in the toolbar now has a folder before it, and under the pointer a copy glyph after it: a click copies the folder's path.

- Themes set the library's surfaces. Six new color keys, in the config file or a theme file, tune the library window's shades: `color.surface.ground` behind the cards, `color.surface.card` for a note card and a folder's front, and `color.surface.border` for a card's rim, each with a `.dark` form. Left out, they derive from the canvas as before: in light, the card is the canvas on a ground 7% darker; in dark, the ground is the canvas and the card is lifted 6% toward white, rimmed at 12%. A folder's dark rim sits halfway between the card and the border.

- Agent apps see the library too. With "Share what is open and selected with agent apps" on, a library window is reported beside the open documents: the folder shown, each folder and note in it by name and file address, which cards are picked and which one the pointer is over. Paper's line reads `Renaissance · 3 selected`, the one picked file's name, or `24 notes, 5 folders` with nothing picked. An agent app can ask where a card is on screen. No text of any note is sent. Still the Ambient Context Protocol 0.2.2: a `Window` with subrole `library` holding a `List` with subrole `folder`, a `Row` with subrole `folder` or `note` for each item.
- Open a folder and Paper shows it as cards. File ▸ Open Folder… (⇧⌘O), the welcome window's Open folder…, a folder dropped on the Dock icon, Finder's Open With, or `paper ~/notes` opens a library window on that folder: its folders as folder cards with their item counts, then its notes as small pages, drawn by Paper's own editor in your theme and newest first, in a grid that scrolls down and never pans. A click walks into a folder or opens a note in its own window, as before; back and forward in the toolbar, as in Finder, with ⌘[, ⌘], a mouse's side buttons, and ⌘↑ for the enclosing folder, walk back out. A card grows a little under the pointer. A right click picks the card under it and opens a menu that grows out from the pointer over a soft wash: Open, Reveal in Finder, Rename, Copy Path and Move to Trash on a card, and Open in New Tab on a folder; New Note, New Folder, Reveal in Finder and Show Hidden Items on empty space. Drag a card and the card itself lifts out of the grid, which closes up behind it; let go over a folder card or a tab and it moves there, anywhere else and it flies back. Cards picked go with the one dragged, and files dragged in from Finder move into the folder they land on. Dragging across the grid draws a selection rectangle, and ⌘-click, ⇧-click or ⌘A pick cards too; a toast at the foot of the window, as on the iPhone, moves them to another folder, renames one, or moves them to the Trash (⌘⌫). A plain click still opens, and it, Escape or a click on empty space lets go of what was picked. Hovering a note shows its file name in a small label under the card. The pointer in the library is a short rounded arrowhead. The grid follows changes on disk, from Paper's windows or any other program. Each folder has its own window, which keeps its size and place, and the welcome window lists the last five folders opened. The cards are the iPhone library's. File ▸ Open… still opens files.

- A worn book page. A new built-in export style, `book-worn`, is `book` as an old letterpress book prints it: the ink a little spread and uneven, its edges not quite true, specks where it missed, and a faint grain and tint in the paper. Pick it in the save panel's Style menu, with `paper export note.md --style book-worn`, or as `print.style`. The look is a new page key, `print.wear`, from 0 to 1, which any style file can set; `book-worn` is `book` with `print.wear = 0.5`. A worn PDF's pages are pictures: the text cannot be selected or searched, links do not click, the page is gray, and the file is about half a megabyte a book page. A page printed with ⌘P is not worn. `paper export --styles` lists the styles there are, built-in and your own, with the file each of yours comes from and the folder a new one goes in.

- A video in a note. A video's path written as an image, `![](clip.mp4)` alone on its line, shows a frame of the video in the page with a play mark, at the video's own shape and no taller than 540 points. A click plays it there, with the system's controls; a click elsewhere pauses it. A button at its top right, or a double-click, opens it in Quick Look. Dropping or pasting a video file into a note writes the line: a video already in the note's folder or below it is linked where it is, and one from elsewhere is copied beside the note, after asking when it is over 50 MB. A PDF export shows the frame.

- Highlights, in eight colors. ⇧⌘H (Format ▸ Highlight, also in the text's right-click menu) opens a color picker over the selection or the word under the caret: a dark disc with eight colors in a ring and a center that removes the highlight. The text takes each color as the pointer passes over it, before anything is written; a click keeps it as one undo step, Esc leaves the text as it was, keys 1 to 8 and 0 pick without the pointer, and Return takes the color picked last. In the file a highlight is `<mark>text</mark>` for yellow and `<mark class="green">text</mark>` for the others (orange, red, pink, purple, blue, teal, green), so the color is a word that an agent or another Markdown reader can see; `==text==` from Obsidian, Typora or Bear shows in yellow. The tint sits behind the text as a rounded band, the markers hide off the paragraph you are in, and highlights show in export, print and tables. A highlight stays on one line.

- Paper tells agent apps where your cursor is. With "Share what is open and selected with agent apps" on and nothing selected, Paper now reports the caret in the front document: its line, its column, and the heading it sits under, so an agent asked to "add this here" knows where here is. The line an agent app shows reads `draft.md · line 42, under “Pricing”` where it used to read `draft.md · (none)`, and follows the caret as it moves. An agent app can also ask where the caret is on screen, as it can for a selection. The heading's text is the one thing newly shared; no other text of the document is sent. Still the Ambient Context Protocol 0.2.2: the caret is a focused `Text` element with subrole `caret` and attributes `line`, `column`, `heading` and `heading_level`.

- An image written after its note opened now appears. An image line whose file did not yet exist was never watched, so a note opened while its images were still being generated kept the alt text until an edit forced a restyle; export, which reads the file at that moment, showed them, and the open note did not. Missing files are now watched too, and the watcher reports the file's appearance (checking with a small backoff, within about two seconds), so the band draws as soon as the file lands.

- Paper words its own line in agent apps. With "Share what is open and selected with agent apps" on, Paper now also says how to name what it shared: the front document and the selected lines, as in `draft.md · lines 12–18`, or `draft.md · (none)` with nothing selected, and ships its enso as a small picture for the agent app to draw beside those words. An agent app that shows what it read before sending, as Sirius does in its composer, uses them. Nothing more of a document is shared than before. Paper speaks the Ambient Context Protocol 0.2.1.

- That line stays current. An agent app that is showing what it read from Paper can now ask to be told when it changes, so selecting other lines while the agent app's composer is open updates the line there without your returning to it. Paper says only that something changed; the agent app reads again. It tells nothing unless such an app has asked, and nothing when the setting is off. (Ambient Context Protocol 0.2.2.)

## 0.9.6 — 2026.11.16

- A pin in the window's top-right corner. While the pointer rests there, a pin shows to the left of the zoom percentage; a click pins the document to the menu bar item, asking for its name as File ▸ Pin Document… does, or unpins it. It is filled while the document is pinned, hides when the pointer leaves, does not come up with the zoom's flash, and is absent for a document not yet saved.
- The menu bar item lists the pinned documents, then New and Open. The recent documents are gone from it; the welcome window and File ▸ Open Recent still list them.
- Export styles. A style sets the look of an exported or printed page: `paper`, the default, is the page as it reads on screen, and `book` sets it like a printed book, on a 5 × 8 in page in Times New Roman, justified and hyphenated, with paragraphs marked by a first-line indent instead of a blank line, headings centered in spaced capitals, black on white, and the page number centered at the foot of every page. `print.style` in the config file sets the default; the save panel's Style menu and `paper export --style book` pick one for a single export. Styles are files of `key = value` lines in `~/.config/paper/styles/`, so you can write your own: any config key, applied for the export only, plus the page keys `text.align`, `hyphenation`, `paragraph.indent`, `heading.align`, `heading.case`, `heading.tracking`, `page.numbers`, and `page.size`, which sets the sheet to a book trim such as `trade` or any `W x H` and wins over the Paper Size menu and `--paper`. A file named like a built-in replaces it. The editor is unchanged.
- A narrow `print.margin` keeps the text centered. Below the page's own inset the side margin was set to zero, the print system moved the left one out to the printer's edge, and the text sat about 17 pt right of center on a 40 pt margin. The side margins now stay at that edge or wider and the inset takes up the rest, so both sides come out equal.
- An outline. View ▸ Show Outline (⌥Tab) lists the document's headings in a quiet column beside the page, under the word Outline, its first entry level with the page's first line, indented by level, in the system sans and soft tones of the theme's ink. It stays in place while the text scrolls; a click eases that heading to the top of the page (at once under Reduce Motion) and puts the caret on it, and the section in view is a shade darker. Headings in code blocks and comments are left out. ⌥Tab shows or hides it in the front window only and is not saved; `outline = on` in the config file, or Settings ▸ Window ▸ Show outline in new documents, opens new documents with it shown. It follows edits and reloads, hides while the window is too narrow to fit it beside the text, and never moves the text. Off by default; the file, export, and print are unchanged. ⌥Tab used to type a literal tab; it now shows and hides the outline.

## 0.9.5 — 2026.11.12

- `paper export notes.md` writes the PDF from the terminal: the pages File ▸ Export as PDF… makes, saved as `notes.pdf` beside the file, or wherever `-o` says, with `--paper letter` or `--paper a4` to pick the page. It prints the PDF's path and opens no window, so an agent can hand you the PDF; it works whether Paper is running or not, and exports the file as saved on disk. A file named `export` now opens as `paper ./export`.
- Page breaks. `<!-- pagebreak -->` alone on a line ends the page in Print and Export as PDF, and what follows starts the next one. It is an HTML comment, so GitHub and other Markdown readers show nothing; in Paper it stays in view, muted, like any comment.
- An export that cannot write its file no longer reaches the printer. The PDF was staged in the destination's folder, and when that folder was missing or read-only the save job fell through to the default printer. The PDF is now staged in a temporary folder and moved into place, and a missing destination folder fails before any page is made.

## 0.9.4 — 2026.11.10

- Tables. A GitHub-style pipe table (a header row, a `| --- | :---: | ---: |` row, and the rows under it) draws as a grid: columns fitted to the page, cells that wrap inside their column, a heavier header with a rule under it, a hairline between rows, and the delimiter row's colons setting left, center, or right. Cells take bold, italic, strikethrough, code, and links. The row the caret is on shows its source, pipes included, and the rest of the table stays a grid; a click on a cell puts the caret at that place in the source. The file is untouched. Tables export and print as the grid, with page breaks between rows. A table inside a list item or a quote stays as typed, and math in a cell shows its source (#7).
- A table's header row can be bold, italic, or plain: `table.header` in the config file, or Settings ▸ Tables ▸ Header row. Bold stays the default. The rule under the header is drawn in each, and bold or italic typed in a header cell still shows.
- A selection highlights text, not the gutter. On a list item, a nested item, or a quote, every line of the highlight starts at the text, so the bullet's column stays clear and a task's circle stays visible beside a selected item. The highlight used to run from the page's edge, over the circle, with a notch where the first line began at the marker. The first item under a blank line keeps its gutter clear too: a hairline of highlight no longer runs from the top of its first line over the circle.
- A nested item's text sits right of its parent's. Under an ordered parent the nested item's text sits at least a marker gap right of the parent's text, while the marker keeps its usual one-step indent.
- Ordered markers change with their level. Tab on an ordered item takes the next outline style under its parent (`I.` → `A.` → `1.` → `a.` → `i.`), or continues the item above at that level; Shift-Tab counts on from the parent level's last item. Bullets stay as typed.
- Sibling items' text aligns. An ordered marker pads to the width of a common marker of its kind (`III.`, `9.`, `D.`), so `I.`, `II.` and `III.`, or `A.` to `D.`, start their text at one x.
- Roman-numeral lists. `ii.`, `iii)`, `IV.` and the rest up to 39 read as ordered list items, in either case, with the hanging indent and caret handling the other markers have, and Return continues them in Roman (`iii.` → `iv.`). A lone `i.` counts as a numeral unless it follows `h.`; a lone `v.` or `x.` counts as one only after a numeral, so lettered lists keep lettering.
- Full screen has no band above the page. The empty toolbar that places the traffic lights is hidden in full screen, where it showed as a strip in the system appearance, and the window's corners square off to the screen.
- A done task's check reads in dark mode. The check is a bitmap baked in the canvas colour, cached under the theme's dynamic colour, so whichever appearance drew first kept its canvas: after light, dark drew a near-white check on its near-white disc, and the circle looked blank. The check now bakes the canvas as resolved for the appearance drawing it, cached per resolved colour.
- A new window opens one step down and right of the front window, or in the middle of the screen when there is no room for the step. SwiftUI cascaded every new window from the oldest one still open, so a third window landed exactly on the second, and once the oldest closed the next started over at the screen's top-left, against the menu bar (#83).
- Agent apps can ask Paper what is open. With Settings ▸ Agents ▸ "Share what is open and selected with agent apps" on, or `ambient.context = on` in the config file, an agent app on this Mac can ask which documents are open, what is selected, and where the selection sits on screen, through the Ambient Context Protocol 0.2.0. Paper listens on this Mac only. Off, the default, opens no port and writes no file.

## 0.9.3 — 2026.10.06

- A document opened from the menu bar item comes to the front. Picking a pinned or recent document, New, or Open… while another app was frontmost opened the window behind it, because the activation Paper asked for was declined; the click now brings Paper forward outright.

## 0.9.2 — 2026.09.29

- A `*` bullet followed by an italic label, as in `* *Context:* text`, keeps its bullet. The star pattern took the marker and the label's opening `*` as one emphasis pair around the space, hid both, and left the label's closing `*` showing. Asterisk emphasis now follows CommonMark: a run opens only before something visible and closes only after it, so `2 * 3 * 4`, `** a **`, and `*** b ***` also stay literal.

## 0.9.1 — 2026.09.27

- Math settings (#80). `math.font` sets math in any of the twelve faces SwiftMath bundles (Latin Modern, the default; TeX Gyre Termes, XITS, Libertinus, Garamond, KpMath and KpMath Sans, Asana, Euler, Fira Math, Noto Sans Math, Lete Sans); inline math keeps matching the text's x-height in each. `math.scale` sizes display and inline math together, 0.5 to 2. `color.math` and `color.math.dark` ink it, following the ink when unset. `math = off` leaves `$` and `$$` as typed and turns `math` fences back into code. Settings ▸ Math has a row for each, and the README a Math section.

## 0.9.0 — 2026.09.27

- Display math (#80). A `$$ … $$` block or a ```` ```math ```` fence draws as the typeset formula, centred at the measure in the theme's ink, scaled down when wider. The caret on any of its rows shows the source, with the formula previewed beneath it; nothing below moves. A formula that does not parse keeps its source visible with the error under it. A faint expand icon in the block's top-right corner, shown on hover, opens the formula enlarged in Quick Look, with ← → across the page's images and formulas; its PDFs live in a temporary folder emptied at every launch. Export as PDF and Print draw math as vector text. Typesetting is SwiftMath 1.7.3, Paper's first package dependency.
- Inline math (#80). `$…$` in a line draws as the typeset formula on the text's baseline, sized to the text around it and in its ink, a quote's included. The caret in the paragraph shows the source. Prices and paths stay prose: no space just inside either `$`, no digit after the closer, `\$` for a literal dollar, and code spans win, so `$5 and $10` and `$HOME` read as typed. A paragraph holding a formula taller than its lines gets taller lines whether the source shows or not, so the caret entering it moves nothing. A formula that does not parse keeps its source, with the error as its tooltip.

## 0.8.1 — 2026.09.12

- Pinning asks for the name first. File ▸ Pin Document… (⇧⌘P) and the pill's Pin Document… open a dialog with the file name filled in; Pin takes it, Cancel pins nothing. Unpinning stays one step. Rename Pin… runs the same dialog on a pin that exists.

## 0.8.0 — 2026.09.12

- Paper in the menu bar, with pinned documents (#77). Settings ▸ Menu bar, or `menu.bar = on`, puts the Enso beside the clock; its menu lists the pinned documents, then the recent ones, then New and Open. File ▸ Pin Document (⇧⌘P) and the corner pill's menu pin and unpin the front document; a pinned document's window closes like any other, and picking it from the bar opens it or brings it forward. The list is Paper's own state in Application Support, so it survives an update and a config reset; a file that has gone stays in the list dimmed, and picking it offers to unpin it. A pin can carry a name shown in place of the file name, set from Settings or Rename Pin… in the pill's menu. Settings lists the pins for naming, reordering by drag, and unpinning; the toggle there, or `menu.bar = off`, takes the item away.
- Links in an exported or printed PDF are clickable: each link's text carries its destination into the file, so a viewer opens it, a wrapped link included. Relative destinations resolve against the document's folder; a `#fragment` stays plain, as the PDF has no anchor for it.
- The number fields in Settings take what you type. Each wrote on every keystroke and the range clamp rewrote the field mid-word, so typing 14 over 40 went 4, 8, 81, 40 and never landed on 14; the field now holds a draft and commits on Return or when focus leaves, clamped once.

## 0.7.6 — 2026.09.06

- Every built-in theme selects the way Enso does: the ink as the block and the canvas as the selected text, from the theme's own pair, in both appearances. Apple, Paper, Slate, Mono, and Spatial used to fall back to a wash of the ink at 13%.
- Settings ▸ Theme has Selection and Selection (dark) rows, a colour well and a hex field each, writing `color.selection` and `color.selection.dark`. The keys reloaded live already; there was no way to set them from Settings. An unset selection shows the tone the editor draws, the ink over the canvas at 13%.
- Lettered lists. A line starting `a. ` or `a) ` (upper case too) is an ordered item like `1. `: the marker mutes and keeps its punctuation, wrapped lines hang under the text, the prefix is one unit for the caret, Return continues `a.` as `b.` and ends the list on an empty item, and `[]` after the marker makes a task. A single letter only; `a.m.` and `ab.` stay prose (#70).

## 0.7.5 — 2026.09.05

- Export as PDF… (⇧⌘E) writes the document as it reads in Paper onto Letter or A4 pages: the same type, spacing, code bands, quote rules, task circles, and images, the body at `print.font.size` (10 pt) between `print.margin`s (64 pt), both in the config and in Settings, at zoom 100% whatever the window shows. Lines wrap to the page. AppKit breaks pages between lines; an image moves whole to the next page. Print… (⌘P) makes the same pages, and its PDF menu saves them; it used to answer with "Error while printing".
- Document how to add Paper and its icon to the ChatGPT/Codex desktop Open menu, with an agent prompt, manual setup, and troubleshooting.

## 0.7.4 — 2026.09.05

- The scroller is the wide one with a track under it, and stays so whether a mouse or a trackpad is attached. macOS used to switch every window between the two styles as the input device changed.

## 0.7.3 — 2026.09.04

- Documents open at the top, every time. AppKit scrolls a text view's caret into view whenever its frame changes size, and the caret sits at the top of a freshly opened document; a band taking its height as its image decoded, or the top margin settling as the window attached, left the document a little scrolled. The viewport now stays put across any frame change that is not typing (#49).
- The launch after an update drops the remembered release, so a record that still read newer than the installed copy cannot keep the badge up; the next daily check finds a real one again.
- The corner badges show a hand pointer on hover: the file name, the zoom percentage, and the update arrow. The text view heard every mouse move as first responder and forced the I-beam back over them.

## 0.7.2 — 2026.09.04

- Code blocks have a copy icon. Hover a block and it fades in at the top-right corner; a click puts the block's lines on the pasteboard, fences and info string left out, and the icon shrinks into a check for a moment before turning back.
- The window can be grabbed again. Since the title band moved into the text view (#61) a press there started a selection; now a press along the traffic lights' row drags the window and a double-click zooms it (#65).
- After an update restarts Paper, the documents that were open come back. The relaunch used to open the app bare, landing on the welcome window (#63).
- The guide is shorter and shows the formatting by wearing it: bold, italic, code, a link, and a task list with a nested item, each naming its key. The terminal section is gone; the agent prompt tells the agent to mention the `paper` command and the default-app switch only to someone who works in the terminal.
- Grammar checking is off by default; `grammar = on` in the config or the switch under Settings ▸ Text turns it on. Spelling stays on.
- A newer release is offered, not fetched. The badge in the bottom-left corner shows a down arrow when one is out and nothing downloads until it is clicked; then the ring fills, the restart loop takes its place, and a click relaunches. Before, the release installed itself the moment it was found.

## 0.7.1 — 2026.09.04

- The "Updated to version" toast sits level with the traffic lights again. It measured them once through the key window, and on the launch that shows it there is no key window yet, so it fell back to a guess and sat too high; it now reads the line from the window it is in, as the title band settles.
- The update badge shows in document windows too. A release installs itself while you write, and the restart loop that follows sat only in the welcome window, which a writer may never open; it now sits in the bottom-left corner of every document as well, the one coloured thing on the page (#62).

## 0.7.0 — 2026.09.04

- Typing in a long document no longer restyles the whole of it on every keystroke. The restyle covers the run of paragraphs around the edit, out to the nearest blank lines and to any fenced block or comment it overlaps, and falls back to the full pass only when a fence or comment changed what is code elsewhere. The styler's share of a keystroke goes from 18 ms at 10 KB, 186 ms at 100 KB, and 2.3 s at 1 MB to about 1, 2, and 11 ms (Debug). The text view's own relayout after an edit, which grows with the text below the caret, is left as it is (#27).
- The scroller runs from the top corner to the bottom one. AppKit was insetting the scroll view by the transparent title area, 66 points, which moved the knob's track down along with the text, so the knob started well below the top while ending at the bottom; the text view now carries that band in its own top margin and the scroll view is not inset at all. The top of the document is scroll position zero again, which is the likely cause of documents opening a little scrolled down (#61, #49).
- The file name, in the top-left corner. The window hides its title bar, so nothing said which file was open; two testers asked. A pill to the right of the traffic lights, the zoom badge's mirror, shows the name for a moment when a document opens or is saved under another name, and comes back while the pointer rests in that corner. `Untitled` before a save; the full path is the tooltip. A click opens a menu: Copy Path, Copy Name, Show in Finder. File ▸ Copy Path, ⌥⌘C, puts the absolute path on the clipboard as plain text, no `file://`, for pasting into a prompt; it is disabled until the document is saved (#55, #54).
- Papel is Paper. The app, the bundle (`org.humanitas.paper`), the `paper` command, the config directory (`~/.config/paper`), the built-in theme, the repository (`humanitas-labs/paper`; old links redirect), and the download (`Paper.dmg`) all take the name. Settings and themes under `~/.config/papel` are not migrated; copy the directory across. A Papel 0.6.1 cannot update itself into Paper, since its check of the downloaded app is bound to the old identifier: download the DMG once, and drop `Papel.app` in the bin along with the `papel` link. Earlier changelog entries keep the old name.

## 0.6.1 — 2026.09.04

- A fence typed above an existing code block no longer swallows everything between them. CommonMark says a closing fence cannot carry an info string, so a bare ``` above a ```sh block ran to that block's closer and drew the paragraph, the sh fence, and its code as one band. Now a fence line of the same character, at least as long, with an info string always opens a block of its own, and a fence left open before it stays literal prose until it gets its own closer. A fence of the other character, or a shorter one, is content as before, so ~~~ around a ``` example and four backticks around three still work (#39).
- Six heading levels are six sizes. `#` through `######` sit at 12, 8, 5, 3, 1, and 0 points above the body, 26 / 22 / 19 / 17 / 15 / 14 at the default; before, the step was 2 points with a floor that left `####`, `#####`, and `######` identical. `######` is body-sized, told apart by the heading weight (#38).
- The spell checker leaves alone tokens that are plainly not words: anything with a digit (a commit hash, a version, a team ID), a hex colour, an acronym of three or more capitals, and anything with a slash, underscore, backslash, or at sign in it or beside it (a path, an identifier, an email). The flagged token is judged together with the run of characters around it, out to a space, bracket, or quote, so `buld` inside `docs/buld.md` goes with its path. Misspellings keep their underline; grammar marks are untouched (#41).
- Papel updates itself. Once a day on launch it asks GitHub for the latest release; when that is newer than the running version it downloads the DMG, checks the app inside is signed through Apple's chain for Papel, and swaps it in over the running copy, removing the old one and leaving nothing in Downloads. A small ring at the bottom left of the welcome window fills while that happens; then it becomes a restart loop, in the theme's accent, the one coloured tone on the page (`color.accent`, teal in Enso), bobbing under the pointer, and a click relaunches. Nothing is interrupted until you click. The first launch of the new version drops a capsule in from the top of the window, level with the traffic lights: a checkmark and "Updated to version 0.7.0". Nothing shows when the app is current, offline, or the request fails, and launch is never delayed; after a failed install the badge turns into a dotted arrow that opens the browser download. `update.check = off` in the config, or the switch under Settings ▸ Updates, turns it off; off never makes the request (#45).
- A hard-wrapped list item no longer shifts sideways when the caret enters its continuation line. The indent before the wrapped text stayed concealed off the active paragraph and revealed on it, so the line jumped right by a space or two with nothing new to see; the indent now stays concealed on the active paragraph as well, like the marker. It is one unit for the caret, as the marker is: the caret never stands inside it, Left from the start of the wrapped text lands at the end of the line above, and Backspace there, or Delete before that newline, removes the newline and the indent together so the lines join cleanly.
- The welcome window opens in the exact middle of the screen. AppKit's `center()` sits a window a little above the middle by design, and at the default size that read as too high; it also shrinks to the screen's visible area when the configured size is larger.
- An image directly under a list item, with no blank line between, keeps its band. The list pass took the line for a hard-wrapped continuation of the item and replaced the spacing the image had reserved, so the text below drew over the picture.
- Spelling and grammar checking can be turned off: `spelling = off` and `grammar = off` in the config, or the two switches under Settings ▸ Text. Turning one off removes its underlines at once and applies to every open window.
- Lists sit closer to the margin: bullets, numbers, and task circles are indented 0.8 of the font size, 12 points at the default 15, instead of 1.4, which put a task's circle and text too far in. `list.indent` in the config, and an Indent slider under Settings ▸ Lists, set the multiple; 0 puts the markers on the margin. Quotes keep their inset.
- Lists no longer reflow when the caret enters an item: the bullet, dash, or number stays rendered on the active paragraph instead of giving way to the source `- ` or `1. `, so nothing below the caret moves as you click down a list. The marker and its gap are one unit for the caret, as the task prefix is: Left from the start of the text lands before the marker, Right lands back at the text, and a selection reaching into it takes it whole. Backspace at the start of the text removes the marker and leaves a plain line, undoably; Delete right before it does nothing. The rule now: syntax you edit by hand (emphasis, links, headings, quotes) reveals on the active paragraph; syntax you edit by command (list markers, task boxes) stays rendered (#50).
- Nested tasks draw as rounded squares, top-level ones as circles, so the levels read apart at a glance.
- Find: ⌘F opens a small pill at the top right, in the zoom badge's style, with a field and a count. Typing selects the nearest match from the caret and tints every match; Return, ⇧Return, ⌘G, and ⇧⌘G step through them, wrapping at either end; Esc closes the pill and leaves the selection on the match. A selected word seeds the field, and Edit ▸ Find ▸ Use Selection for Find sets the query without opening it. Find runs over the source, concealed syntax included. The Edit menu gains the Find submenu SwiftUI left out (#21).
- Task lists: the circle stays on the line the caret is on; `- [ ]` no longer shows as raw text when you edit the item, and the text no longer shifts sideways on the way in. The prefix is one unit for the caret: Left from the start of the text lands before the item, Right lands back at the text, Shift-Left selects the prefix whole, and Up or Down never lands inside it. Backspace at the start of the text removes the whole prefix and leaves a plain line, undoably; Delete right before the prefix does nothing. A click on the circle flips the item on the focused line too. Copy still carries the source (#53).

## 0.6.0 — 2026.09.03

- Zoom: ⌘+ and ⌘− step the view, ten percent at a time around actual size and in larger steps further out, from 50% to 300%; ⌘0 returns to actual size, and the three sit in the View menu. A badge in the window's top-right corner shows the percentage on every change and while the pointer rests there; click it, type a percentage, and press Return to set the view to exactly that. The whole page scales together, body, headings, measure, indents, code inset, and margins, so it keeps its proportions; it is a lens for the monitor you are on, not a change to the typography. The scale is kept per machine in the app's defaults and never written to the config or a preset, so those stay the same on every machine (#13).

- Task lists: `- [ ]` and `- [x]` draw as a circle in place of the list marker, a ring for an open item and an ink disc with a check for a done one, whose text recedes into the quote ink. A click on the circle flips the source between `[ ]` and `[x]`, undoably, with the disc growing out of the ring; the caret on the line shows the raw marker. Return after a task continues with `- [ ] `, and Return on an empty task ends the list. `[X]` counts as done; anything else in the brackets is a plain item. Typing `[]` at the start of a line makes an open task, `- [ ] `, with or without a list marker before it; ⌘Z gives back the typed pair (#37).
- `papel --set-default` makes Papel the app that opens `.md` and `.markdown` files, and a Make Default button in Settings ▸ CLI does the same; Get Info's Change All is no longer the only way. The agent prompt in the guide and the README now also has the agent open a test note with `papel`, so the command is seen working, and ask whether Papel should be the default app before running the command.

- Paste an image (a screenshot, a picture copied from a browser) and it lands as a PNG beside the document, named after the document and the moment (`notes-20260903-141205.png`), with `![](notes-20260903-141205.png)` inserted on its own line at the caret. A Finder copy or drop of an image file is copied the same way, keeping its format. `image.paste.directory = assets` in the config puts them in a subfolder of the document's, created on demand. An unsaved document runs the save sheet first, since there is no folder to write into. ⌘Z removes the line; the file stays (#36).

## 0.5.2 — 2026.09.03

- Align the README and welcome guide with configuration defaults and image-paste behavior. Clarify render-probe setup, update the architecture overview and decision index, and record the revised concealment mechanism without rewriting its history.

## 0.5.1 — 2026.09.03

- A click no longer selects a character or two. The clicked paragraph revealed its concealed syntax while the mouse was still down, the text shifted under the pointer, and the tracking loop read the shift as a drag. The reveal now waits for mouse up (#42).
- `_emphasis_` and `__strong__`, the CommonMark underscore spellings, style and conceal like their asterisk twins. An underscore counts only at a word boundary, so `snake_case_name`, `a_b`, `_leading`, and `trailing_` stay literal; a pair inside a code span or an HTML comment stays literal too. ⌘I and ⌘B still write asterisks and now unwrap the underscore forms (#47).

## 0.5.0 — 2026.09.03

- Defaults: font size 15 (was 14), paragraph spacing 11 (was 12), and letter spacing −0.02 (was 0).
- Font smoothing is off by default: glyphs draw at their true weight, as Safari draws them. `font.smoothing = on` in the config, or the switch in Settings, brings macOS's smoothing back.
- A guide on first launch: a Markdown document, opened in the editor itself, with what Papel is, the shortcuts, the prompt to paste into an agent, where the `papel` command was installed (or how to install it), and how to make Papel the default app for Markdown, under the mark. It is written to `~/Library/Application Support/Papel/welcome.md`, so nothing lands in your folders, and a Guide item on the welcome window opens it again, rewriting it only when it is gone.
- A welcome window when there is nothing to open: on launch without a document, and on a Dock click with no window up. It lists New, Open, Settings, and up to five recent documents on ⌘1 to ⌘5 under the Enso mark and a greeting, and closes itself once a document window opens.
- `color.ink.label` and `color.ink.label.dark`: the ink of the welcome window's section titles and row icons. Enso sets it to #68737E in both appearances; other themes derive it from the ink like the quote tone.
- Settings' Command Line section is now CLI.
- The `papel` command installs itself: on launch, a symlink goes into the first directory you own on your shell's PATH (`/opt/homebrew/bin`, `/usr/local/bin`, `~/.local/bin`, `~/bin`), and is repaired when the app moves and the link no longer resolves. Settings ▸ CLI shows where it is, installs it into `/usr/local/bin` with your password when nothing else is writable, and removes it; a removed command stays removed (#18).
- `papel --help` and `papel --version`; `--` ends the options. Files are passed as absolute paths, so names that begin with a dash open instead of tripping `touch`, and a missing app fails with a message instead of silently doing nothing.

## 0.4.0 — 2026.09.03

- Strikethrough: `~~text~~` draws struck through, the tildes muted on the active paragraph and concealed off it like the other inline delimiters. Only the double tilde counts, so `~5 minutes` stays prose; a pair inside a code span or an HTML comment renders literal. ⌘⇧X and a Strikethrough item in the Format menu toggle it around the selection or the word under the caret (#12).

## 0.3.1 — 2026.09.02

- Rename the app from Paper to Papel: target, bundle identifier (`org.humanitas.papel`), attribute and notification keys, the `papel` command-line launcher, the DMG, and the configuration directory. The configuration directory is now `~/.config/papel/`. The site moves to papel.sh.
- Add the `enso` theme, white under the ink #2D2B29 and, in the dark appearance, Spatial's #191B1D under #F4F9FA, and ship with it, line height 1.2, and paragraph spacing 12 as the defaults.
- Weights are numbers: `font.weight` (new, default 400) and `heading.weight` (default 500) take any value from 100 to 900, or the CSS names. New York and any variable face take the exact value on the weight axis; a static family takes its nearest face. Bold runs three hundred above the body weight. Settings gets sliders for both.
- `color.selection.ink` and `color.selection.ink.dark`: an ink for selected text, for themes whose selection is a solid rather than a tint. Unset keeps the text's own colour. Enso's selection is now that solid: #353535 under #F9F9F9 in the light appearance, the inverse in the dark.
- A `font.smoothing` key, and a Font smoothing switch in Settings: on applies macOS's smoothing, which thickens every stem a little; off draws glyphs at their true weight, as Safari does. On by default.
- The block-quote rule is a pill: its ends are rounded at half its width, in the app and on the site.
- Double-click a block image to open it in the system Quick Look panel, zoomed out of its band, with ← → across the document's images and Open with Preview one click away. The pointer is the arrow over an image, and a click on one leaves the caret alone so the source line stays concealed and the band stays put (#34).
- A single click marks an image with a wash of the ink that eases in over a third of a second, as Messages does, and eases out on the next click or keystroke.
- Code never keeps a spelling underline. The checker on current macOS writes its marks straight into the layout manager rather than through the text view's result handler, so the layout manager now refuses the mark wherever the characters are code (a fenced block, an inline span, a link or image address) and keeps it for prose; a mark laid down before a span is styled still comes off on the next restyle.
- Text checking leaves the `(destination)` of a link or image alone: a path or URL is not prose, so it no longer collects spelling underlines. Link text and alt text are still checked.
- HTML comments recede: `<!-- … -->`, across lines, draws in the muted ink with its delimiters in view and nothing inside it treated as Markdown; a comment never closed runs to the end of the document, as a browser reads it, and one inside a code fence stays code (#29).
- Decode only the images the viewport asks for: the text view tells the image store which bands its real viewport shows and which lie within one viewport of it, and the store decodes those, visible first, one at a time. Drawing looks only in the cache — AppKit paints well past the viewport for responsive scrolling, and the previous draw-driven decode pulled in every image it prepared, so a forty-image document decoded most of its images on open and cycled through the cache budget. Visible images are pinned against eviction, a file no longer demanded leaves the queue, a decode that finishes after losing demand is discarded, and a file rewritten mid-decode has its stale result dropped and decodes again. Opening the forty-image fixture now decodes three files (one visible, two prefetched) and idles at 0% CPU.
- Count decoded bitmaps by their actual bytes: the store had sized entries from the image rep's pixel count, which reports the display scale, so the 256 MB budget held under three Retina-sized bitmaps instead of sixteen and evicted constantly.

## 0.3.0 — 2026.09.02

- Decode images lazily, off the main thread: styling reserves each band from the file header alone, the bitmap decodes on a serial background queue the first time its band is drawn (so images that never scroll into view never decode), and the band shows a quiet panel of the final size until it lands. A document naming forty large images opens without a freeze (#30).
- In-document anchors: clicking `[text](#fragment)` jumps to the heading whose GitHub-style slug matches (lowercase, punctuation dropped, spaces as hyphens; repeated headings count `-1`, `-2`…), placing the caret on the heading and scrolling it into view. A fragment naming no heading does nothing (#28).
- Keep a keystroke that lands while an external file change is being adopted: the deferred clean-mark now checks the buffer still matches the adopted disk content, so the unsaved-change protection survives (#25).
- Back off file-watcher re-arming while a path stays missing: each failed open doubles the wait up to 2 s instead of retrying every 50 ms forever (#26).
- Bound image resources: decoded bitmaps live in a least-recently-used cache with a byte budget and entry limit, and a document watches at most 64 image files at once (#23).
- Leave image-looking lines inside fenced code alone: they render literal as before, and now also neither resolve, decode, nor watch the file they name (#24).

- User-defined themes: a file in `~/.config/papel/themes/<name>` holding `color.*` keys is a theme, selected by `theme = <name>`, listed in Settings under the built-ins, and reloaded live when edited. A file named like a built-in replaces it; keys a file leaves out take Papel's values; the config's `color.*` overrides still layer on top. Settings gains Save as Theme…, which writes the colours in use to a file and selects it, and Delete Theme for custom ones. A `theme` name nothing resolves to falls back to Papel without being rewritten, so a file added later is picked up.
- Theme tones beyond canvas and ink: `color.ink.muted`, `color.ink.quote`, `color.selection`, `color.code.background`, and `color.rule`, each with a `.dark` form, name the tones that were only ever the ink at an opacity. A theme file or the config may set any of them; the rest keep deriving, so every existing theme is unchanged.
- Render block images: `![alt](file)` alone on a line draws the file under it, scaled to fit the measure and never up past its natural size, with the source concealed off the active paragraph and shown above the image on it. The band is the paragraph's spacing, so the source stays untouched (save, undo, find, copy see `![…](…)`) and the caret entering the line moves nothing. Relative paths resolve against the document's file, which the editor now receives explicitly and follows across Save As; links open against it too, so an untitled document no longer resolves them against the home folder. A missing file shows its alt text muted and italic. Remote images are not fetched — no request leaves the machine when a document opens — and stand as their alt text; an image rewritten on disk is decoded again on the next restyle.

## 0.2.0 — 2026.08.30

- Leave code out of text checking: spelling and grammar underlines, smart quotes, and text replacements no longer touch fenced blocks or inline `code` spans, while the rest of the document keeps them. The check results are filtered as they arrive rather than toggling checking off.
- Chip a wrapped inline code span per line fragment, each chip clamped to the glyphs it holds: TextKit's background rects are selection-shaped, so a wrapping span used to stretch its first chip to the trailing edge and start the next at the left margin.
- Repaint the area a shortening edit vacates: every TextKit display invalidation is character-based, so the strip below the new last line held no characters and kept the old one's pixels — deleting a newline could leave the final paragraph apparently duplicated until a selection sweep repainted it.
- Start the title on the first letter typed into an empty document: it lands as `# ` plus the letter, one undo step, visible in the source. Syntax starters (`#`, `-`, `*`, `>`, a backtick, a digit, whitespace) begin as typed, so lists, quotes, and hand-typed headings are untouched.
- Ghost a title placeholder on an empty document — `# Untitled` in the H1 face at the muted syntax ink, marker shown as it would be on the caret's paragraph — so a fresh page reads as a page instead of a blank canvas. The caret stands in the ghost at the title's full height, and the first keystroke clears it.
- Ship a command-line launcher at `Papel.app/Contents/Resources/papel`: `papel file.md` opens documents from the terminal (creating any that do not exist yet), `papel` alone opens the app. Installed by symlinking it onto the PATH; it resolves the app bundle from its own location. `docs/claude.md` covers pointing Claude or another agent at it.
- License Papel under the MIT License, move build and test instructions into `docs/build.md`, and remove the private Spatial reference image from the repository.
- Reload documents edited by other programs: each window watches its file
  (vnode events, atomic-save rename handled) and a clean buffer adopts the
  disk content in place, selection preserved, without marking the document
  edited. A buffer with unsaved changes keeps them and surfaces the
  conflict on save, as before.
- Open links on a plain click (drag still selects; ⌘-click still works)
  and show a pointing-hand cursor over link text.
- Native mouse-wheel scrolling: the custom notch-easing animation is
  removed — it fought the system's acceleration and launched the viewport
  on physical mice.
- Render fenced code blocks: backtick or tilde fences set their lines in
  the code font on a quiet rounded band (the theme's ink at 5.5 % over the
  canvas). Content is literal — emphasis, lists, links, and arrows inside
  a fence stay as typed — and the fence lines conceal off the active
  paragraph, reading as the band's padding. An unterminated fence stays
  prose. No syntax highlighting yet.
- Continue lists on Return: pressing Return in a list item's text starts
  the next item with the same indent, block-quote prefix, and marker gap —
  unordered markers repeat, numbers count up, and a letter suffix advances
  (`1a)` → `1b)`). Return on an empty item removes its marker instead,
  ending the list. Splitting an item mid-line hands the tail to the new
  item. The continuation is one undo step.
- Conceal heading markers (`#`…`######` and the following whitespace) on
  every paragraph the selection does not touch, so heading text sits on the
  margin; the paragraph under the cursor shows its full source. Concealment
  is a glyph-generation decision in the layout manager (`.null` glyph
  properties on a `.concealable` attribute) and never edits the text, so
  saving, undo, find, copy, and select-all see the unchanged source.
- Restore the block-quote rule, which the opaque canvas had been painting
  over, by drawing it in `drawBackground(in:)`; quoted text is set in a
  softer ink (62 %).
- Conceal block-quote markers (`>`, nested `> >`, and their spaces) off the
  active paragraph; quote text is inset by the list indent with the rule
  standing on the text margin as the only cue, and consecutive quote lines
  keep only line spacing between them so a hard-wrapped quote reads as one
  block.
- Conceal inline delimiters (`**`, `*`, `` ` ``) the same way; bold, italic,
  and code faces stay while the punctuation hides off the active paragraph.
- Align hard-wrapped list items: non-blank lines following an item without
  a marker of their own are styled as continuations, flush under the item's
  text with no spacing between. Leading spaces or tabs on such a line (source
  that indents the wrap under the marker) are concealed off the active
  paragraph, so the continuation starts exactly where the item's text does.
- Ease mouse-wheel scrolling: each notch moves the viewport 60 pt toward an
  accumulated target over 180 ms with an ease-out, the way browsers scroll,
  instead of jumping. Trackpad scrolling (pixel-precise deltas with the
  system's own momentum) is untouched.
- Replace `->` with `→` in the source as it is typed, like smart dashes;
  ⌘Z restores the pair. `-->`, `<->`, and code spans are left as typed.
- Draw `->` as `→` off the active paragraph (the `-` concealed, the `>`
  drawn with the arrow glyph); code spans and `-->` are left alone. The
  glyph-substitution attribute is renamed from `listMarker` to
  `glyphSubstitute` now that it serves more than list markers.
- Style Markdown links: `[text](destination)` shows the text underlined
  with `[` and `](destination)` concealed off the active paragraph. ⌘-click
  opens the destination (absolute URLs as they are, paths relative to the
  document); a plain click places the caret as usual. Format → Add Link (⌘K)
  wraps the selection or the word under the caret, filling the destination
  from the clipboard when it holds a URL.
- Add inline formatting to the Format menu: ⌘B bold (`**`), ⌘I italic (`*`),
  ⌘U underline (`<u>`), ⌘E code (`` ` ``). Each toggles the delimiters
  around the selection or the word under the caret and unwraps when they are
  already there; a caret in whitespace inserts an empty pair to type into.
  Edits are plain source changes with undo. `<u>…</u>` renders underlined,
  with the tags muted and concealed off the active paragraph.
- Treat ordered markers with a letter suffix (`1a)`, `1b.`) as list items, with
  the same indent, gap, and hanging wrap as `1.`.
- Render unordered list markers as Apple Notes' two list kinds off the
  active paragraph: `-` as a dashed list (`–`), `*` and `+` as a bulleted one
  (`•`), by glyph substitution in the layout manager; the source characters
  are untouched. Items are inset from the margin (1.4 × body size), the
  marker is kerned half a body size clear of the text (after its last
  character only, so `1.` is not spread apart), and wrapped lines hang under
  the item's text.
- Draw the quote rule from the whole quote run on every redraw; a partial
  redraw of one wrapped line used to leave a slit in the rule at that line's
  leading until the next full redraw.
- Remove the file-name label from the top-left corner; the deeper title
  area put it under the traffic lights.
- Give the window Spatial's chrome: an empty unified toolbar deepens the
  title area so the traffic lights sit further in and down, and the content
  is masked with a continuous 16 pt corner over a clear window so the shadow
  follows the rounder edge.
- Add `window.width` and `window.height` for the size of new windows
  (default 1400 × 900, Settings → Window); each window keeps its own size
  afterwards.
- Add `letter.spacing` (points of tracking, negative tightens) to the config
  and Settings.
- Add themes: `theme = paper | sepia | slate | mono | spatial-dark |
  apple-dark`, each with light and dark canvas and ink (the two dark themes
  are dark in both), plus `color.canvas`, `color.ink`, `color.canvas.dark`,
  and `color.ink.dark` hex overrides. Settings gets a theme picker and colour
  wells; presets capture the theme with the type settings. Muted punctuation,
  selection, and the quote rule derive from the ink.
- Add concealment tests (attribute ranges, glyph properties, arrow-key,
  multi-paragraph, undo, typing paths) and a concealment render probe; the
  restyle probe now measures the concealment overhead against the same view
  (within noise at 10K, 100K, and 1M characters).
- Keep line and document height identical whether a heading's markers are
  shown or hidden: layout is invalidated through to the end of the document,
  since a partial invalidation double-counted paragraph spacing and shifted
  everything below.
- Add presets: named copies of the settings saved as files in
  `~/.config/papel/presets/`, with a picker in Settings to apply one, Save
  as New Preset, and Delete. Applying writes the preset's values into the
  config file; the preset stays active across launches, and edits made while
  it is active are written into it, so there is no separate update step.
- Highlight selected text in a warm grey drawn from the ink instead of the
  system accent blue.
- Draw the canvas in the text view again so it is opaque and scrolling blits
  instead of redrawing every visible line.
- Set `#` at body + 10 pt (was + 8); `##` and below are unchanged.

## 0.1.0 — 2026.08.30

- Establish the native macOS document application.
- Add the minimal full-window editorial writing surface.
- Preserve ordinary UTF-8 Markdown through native open and save behavior,
  including byte-order marks and CRLF line endings.
- Import `net.daringfireball.markdown` as the Markdown document type.
- Skip restyling during input-method composition.
- Set body type at 14 pt on a 640 pt measure after live review; prefer the
  installed Test Family with the system serif as fallback.
- Draw the insertion point as a 2 pt rounded bar sized to the glyph box.
- Read settings from `~/.config/papel/config` (`key = value`, commented
  template written on first launch, `$XDG_CONFIG_HOME` honoured) and apply
  them live to open windows on save: `font.family`, `font.size`,
  `line.height`, `paragraph.spacing`, `measure`, `heading.weight`. Settings (`⌘,`) edits the same keys with
  sliders and writes them back into the file, preserving comments, and opens
  over a full-screen document.
- Set headings at the family's Medium weight by default (nearest installed
  face otherwise).
- Style block quotes: muted marker, italic content, hanging indent, and a
  vertical rule in the margin.
- Size the insertion point from the tallest font on its paragraph so it
  matches headings.
- Pad and pixel-align redraw rects so fractional line metrics leave no
  selection streaks.
- Show the file name in a quiet system-sans label inset from the top-left
  corner.
- Keep ⌃⌘F full screen working after the View menu's toolbar items are removed.
- Add document, styler, and selection tests plus an opt-in render and restyle
  timing probe.
