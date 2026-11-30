# Using Paper

Everything Paper does beyond opening a file and letting you write. The [README](../README.md) is the short version.

## Writing

Markdown renders as you type. Off the paragraph you are in, the syntax hides: `**bold**` reads as **bold**, a heading loses its `#`, a link shows its text, a list its bullets. Put the caret in a paragraph and its syntax comes back to edit. The file on disk is always exactly what you typed.

Spelling is checked as you type, and grammar can be (`spelling`, `grammar`); code, math, and link addresses never are.

## Shortcuts

| Keys | Action |
| --- | --- |
| ⌘B / ⌘I / ⌘U / ⌘⇧X / ⌘E | toggle `**bold**`, `*italic*`, `<u>underline</u>`, `~~strikethrough~~`, `` `code` `` around the selection or word |
| ⇧⌘H | highlight the selection or word: opens the color picker over it |
| ⌘K | add a link, destination from the clipboard when it holds a URL |
| ⌘F / ⌘G / ⇧⌘G | find; next and previous match. Return and ⇧Return step from the field, Esc closes |
| click / ⌘-click | open a link |
| double-click an image | open it in Quick Look |
| click the corner icon on a `$$` formula | open it enlarged in Quick Look |
| paste or drop an image | saved beside the document, inserted as `![](…)` |
| ⌘+ / ⌘− / ⌘0 | zoom the view in and out, back to actual size; click the badge at the top right to type a percentage; per machine, never written to the config |
| ⇧⌘E / ⌘P | export the document as a PDF, or print it, as it reads here on Letter or A4 pages |
| ⇧⌘P | pin the document to the menu bar, or unpin it |
| ⌥Tab | show or hide the outline of headings beside the page, in the front window |
| ⌥⌘C | copy the file's path as plain text |
| ⌘, | settings |

## Highlights

⇧⌘H, or Highlight in the text's right-click menu, opens the color picker over the selection or the word under the caret: eight colors in a ring, and a struck-through center that removes the highlight. The text takes each color as the pointer passes over it; a click keeps it, and Esc or a click elsewhere leaves the text as it was. Keys 1 to 8 pick a color, clockwise from red at the top, 0 removes the highlight, and Return takes the color under the pointer, or the one you picked last. With the caret inside a highlight, the picker acts on the whole of it.

In the file a highlight is HTML's `<mark>`: `<mark>text</mark>` for yellow, and `<mark class="green">text</mark>` for the others (`orange`, `red`, `pink`, `purple`, `blue`, `teal`, `green`), so the color is a word an agent or another reader can see. Paper also shows `==text==`, as Obsidian, Typora and Bear write it, in yellow. A highlight stays on one line and may hold bold, italic and code. Highlights export and print.

## The window

The window has no title bar. Rest the pointer in the top-left corner and a pill shows the file's name, with the full path as its tooltip; click it to copy the path or the name, or to show the file in Finder.

## Outline

View ▸ Show Outline (⌥Tab) lists the document's headings under the word Outline, in a column beside the page, indented by level, its first entry level with the page's first line. It stays put while the text scrolls; click a heading and the page glides to it, with the caret at its start (it jumps at once when Reduce Motion is on). The outline is set in the system sans in soft tones of the text's ink; the heading of the section you are reading is a shade darker. Headings in code blocks and comments are left out. ⌥Tab shows or hides it in the front window only, and nothing is saved. Whether new documents open with it shown is a setting: `outline = on` in the config file, or Settings ▸ Window ▸ Show outline in new documents; changing it leaves open windows as they are. The column hides while a window is too narrow to fit it beside the text, so the text never moves. With the outline taking ⌥Tab, that key no longer types a literal tab.

## Images

An image alone on its line, `![alt](file.png)`, draws in the page, scaled down to the width of the text when it is wider. Double-click it to open it in Quick Look, with ← → across the document's images.

Pasting or dropping an image into an unsaved document asks you to save first. Images go beside the document by default; set `image.paste.directory = assets` to use a relative subfolder instead. Undo removes the inserted Markdown, but keeps the image file.

## Math

LaTeX between dollar signs is typeset in place, the way GitHub reads it. `$E = mc^2$` in a line sits on the text's baseline; a `$$ … $$` block, on one line or several, or a ```` ```math ```` fence, is centred on its own. Click into the paragraph to edit the source; nothing below it moves. Prices and paths stay prose: there is no space just inside either `$` of a formula and no digit after its closer, so `$5 and $10` and `$HOME` read as typed, and `\$` is a literal dollar. Hover a display formula and click the icon in its corner to open it enlarged. Math exports and prints as vector type.

Typesetting is [SwiftMath](https://github.com/mgriebling/SwiftMath), which covers most of the LaTeX math people write day to day (fractions, roots, sums and integrals, matrices, `cases`, Greek, accents, `\text`); a command it lacks, like `\operatorname`, shows its source with the error. `math.font` picks the typeface, `math.scale` the size, `color.math` the ink, and `math = off` leaves every dollar as typed. Settings (⌘,) has the same under Math.

## Tables

A pipe table, the kind GitHub reads, draws as a grid: a header row, a row of dashes under it (`| --- | :---: | ---: |`, the colons setting left, center, or right), and the rows that follow. Columns are fitted to the page and cells wrap inside them, so a table with sentences in it stays a table. Outer pipes are optional and `\|` is a literal pipe.

Click a cell and that row shows its source, pipes and all, with the caret where you clicked; the rest of the table stays a grid. Editing is plain text: there is no Tab between cells and nothing re-pads the pipes in the file. A table inside a list item or a quote stays as typed, and math inside a cell shows its source.

## PDF and print

Export as PDF (⇧⌘E) and Print (⌘P) make the same pages: the document as it reads on screen, on Letter or A4, at the size and margin set by `print.font.size` and `print.margin`.

### Styles

A style sets the look of the page. `paper`, the default, is the page as it reads on screen. `book` sets it like a printed book: a 5 × 8 in page in Times New Roman, justified and hyphenated text, paragraphs marked by a first-line indent instead of a blank line (none after a heading, a list, or any other block), headings centered in spaced capitals, black on white, and the page number centered at the foot of every page. `book-worn` is `book` printed long ago: the ink a little spread and uneven, with specks and a faint grain in the paper. `print.style` in the config file picks the style Export and Print use; the save panel's Style menu and `paper export --style` pick one for a single export. The editor never changes.

A style is a plain file of `key = value` lines, and you can write your own: put it in `~/.config/paper/styles/` under the name you will call it by, and it appears in the Style menu and answers to `--style`. A file named `book` or `paper` replaces that built-in. A style can set any key from the config file, applied for the export only (`font.family`, `print.font.size`, `print.margin`, `line.height`, `heading.weight`, `color.ink`, and the rest), and these page keys:

| Key | Values | Default |
|---|---|---|
| `text.align` | `left` or `justified` | `left` |
| `hyphenation` | `on` or `off` | `off` |
| `paragraph.indent` | first-line indent in ems; above 0, the blank lines between paragraphs close up | `0` |
| `heading.align` | `left` or `center` | `left` |
| `heading.case` | `as-typed` or `upper` | `as-typed` |
| `heading.tracking` | space between a heading's letters, in ems | `0` |
| `page.numbers` | `on` or `off` | `off` |
| `print.wear` | `0` to `1`: how worn the exported page looks; `0.5` is `book-worn` | `0` |
| `page.size` | `letter`, `a4`, `a5`, `trade` (6 × 9 in), `digest` (5.5 × 8.5 in), `pocket` (4.25 × 6.875 in), or `W x H` in inches, or with `mm` or `pt` after it (`5 x 8`, `148 x 210 mm`); it wins over `--paper` and the Paper Size menu | the chosen paper |

The built-in `book` is this file:

```
font.family = Times New Roman
font.weight = 400
heading.weight = 400
letter.spacing = 0
line.height = 1.12
paragraph.spacing = 2
print.font.size = 11
print.margin = 40
page.size = 5 x 8
color.canvas = #FFFFFF
color.ink = #000000
color.canvas.dark = #FFFFFF
color.ink.dark = #000000
text.align = justified
hyphenation = on
paragraph.indent = 1
heading.align = center
heading.case = upper
heading.tracking = 0.12
page.numbers = on
```

A worn page is a picture of the page. A PDF exported with `print.wear` above 0 has no text to select or search and no links that click, is gray whatever its colors were, and is much larger: about half a megabyte a book page. Use `book` for a file to read on screen or to send as text, and `book-worn` for one to look at or print. Wear is for exported PDFs only; a page printed with ⌘P is never worn.

To start a new page, put `<!-- pagebreak -->` alone on a line. Whatever follows opens the next page. It is an HTML comment, so GitHub and other Markdown readers show nothing; in Paper it stays in view in the muted ink, like any comment, and is left off the printed page.

From the terminal, `paper export notes.md` writes `notes.pdf` beside the file and prints its path. `-o out.pdf` names another place, `--paper letter` or `--paper a4` picks the page (without it the system's paper is used), and `--style book` picks the style (without it, `print.style`). `paper export --styles` lists every style, where each comes from, and the folder a new one goes in. A style name nothing answers to is a usage error that lists the styles there are. No window opens and Paper does not need to be running, so an agent can make the PDF for you. It exports the file as saved on disk, not unsaved edits in an open window. The command exits 0 on success, 1 when the export failed, and 2 when the arguments were wrong.

## Menu bar and pins

Paper keeps an item in the menu bar, beside the clock, listing your pinned documents, then New and Open. Pin the front document with File ▸ Pin Document… (⇧⌘P) or from the file pill's menu; it asks for a name, the file name by default. Settings ▸ Menu bar renames, reorders, and unpins them, and `menu.bar = off` takes the item away.

## Themes and presets

`theme` picks one of the built-in themes (enso, apple, paper, slate, mono, spatial), each with a light and a dark pair that follows the system. Any colour can be overridden with a `color.*` key, and Settings can save the current colours as a theme of your own, a file in `themes/` beside the config. A preset is a saved set of every setting, applied from Settings in one step.

## Default app for Markdown

`paper --set-default` makes double-clicking a `.md` or `.markdown` file open Paper; so does *Make Default* in Settings (⌘,) under CLI. By hand: select any Markdown file in Finder, press ⌘I (Get Info), choose Paper under *Open with*, and click *Change All*….

## Configuration

Settings live in `$XDG_CONFIG_HOME/paper/config` when set, otherwise `~/.config/paper/config`. The file is written as a commented template on first launch and applied live to open windows whenever it is saved. Settings (⌘,) edits the same file. Selected defaults are shown below; the generated template documents every key.

```ini
font.family = New York
font.size = 15
line.height = 1.2
paragraph.spacing = 11
letter.spacing = -0.02
font.smoothing = off
spelling = on
grammar = off
measure = 640
list.indent = 0.8
theme = enso
window.width = 1400
window.height = 876
print.font.size = 10
print.margin = 64
math = on
math.font = latin-modern
math.scale = 1
table.header = bold
outline = off
```
