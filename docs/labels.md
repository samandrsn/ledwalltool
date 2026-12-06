# Cable Labels

Print a label for every cable in the show, filled in and colored from the project.

Open it with **Export ▸ Cable Labels…** (⇧⌘L) or the tag button in the toolbar.

![Label designer](images/v13-labels.png)

## The window

- **Left:** templates, which cables to print, and the sheet.
- **Middle:** the label at full size (**Design**) or the printed pages (**Sheet**).
- **Right:** the selected element, or the template itself when nothing is selected.

The design view shows a real cable. Step through cables with the arrows under the label to see how long names and missing values come out.

## Templates

Five built-in templates come with the app. Each one is set up for the cables it suits:

| Template | Sheet | Prints |
|---|---|---|
| Cable Flag | Avery 5160 | Cat5e and backfeeds. Screen-color band, port-color body with the port ID, fiber core dots, copy tag (X1, X2) and the wall name |
| Distro Strip | Avery 5160 | Cat5e. Two-tone screen background, wall and distro header, port, destination panel, lengths either side of the logo, fiber cores |
| Simple Wrap | Avery 5167 | Cat5e and power. Port-color tab, port, length, wall and first panel |
| Power Circuit | Avery 5160 | Power and Socapex. Phase-color tab, circuit, Socapex position, length, panels and load |
| Fiber Trunk | Avery 5160 | Fiber and trunks. Distro-color body, from/to, cores as dots |

The first change you make to a built-in template saves a copy under **This Project**, so the built-in stays as it was. Right-click a template to **Duplicate** it, **Save to My Templates** (kept on this Mac and offered in every project), or delete it.

**New Blank Template** starts a label at the size of any sheet in the list.

![Distro Strip labels on an Avery 5160 sheet](images/v13-labels-distro-strip.png)

## Company logo

Set your logo once under **Company Logo** on the left: PNG, JPEG, PDF or SVG (a PNG with a transparent background works best). It's saved in the project. Any **Company Logo** element on a template prints it, fitted to the element's box and aligned left, center or right. The Cable Flag and Distro Strip templates already have one. With no logo set, the element prints the company name from the title block, or whatever text you give it in the inspector.

For a one-off picture that isn't your logo, use **Add ▸ Image…** instead. That image is stored in the template itself.

## Designing

- **Add** text, a rectangle, a circle, a line, your company logo, an image, or a pair of fiber core dots.
- **Drag** an element to move it and drag a corner to resize it. Positions snap to 0.5 mm; hold ⌘ while dragging to turn snapping off.
- The **arrow keys** nudge by 0.25 mm, or 2 mm with ⇧. ⌫ deletes and ⌘D duplicates.
- **Forward** and **Backward** change the stacking order. Later elements draw on top.

### Fields

Text can mix plain words with fields in braces. **Insert Field** lists them all:

| Field | Example |
|---|---|
| `{port}` | 1A-3, IL-C2a, CENT-S1 |
| `{wall}`, `{wallCode}` | Center, CENT |
| `{source}`, `{distro}` | XD 1A, 1A |
| `{processor}` | Processor 1 |
| `{length}` | 25′ or 10 m |
| `{from}`, `{to}` | 1A-3, 5.8 (column.row of the first panel) |
| `{medium}` | Cat5e, Power, Fiber trunk |
| `{phase}`, `{soca}` | L1-L2, CENT-S1 · 3 |
| `{cores}` | 1-2 |
| `{panels}`, `{load}` | 14, 92% |
| `{copy}`, `{copies}` | 1, 2 |
| `{company}`, `{project}`, `{venue}`, `{client}` | From the title block and project |

If every field in a part of the text (between ` · ` separators) is empty, that part is left out. `{panels} panels · {load}` prints only the load on a Socapex multicable, which has no panel count.

A field name the app doesn't know is printed as typed, so a typo shows up on the preview.

### Colors

Any fill, outline or text color can be a fixed color or follow the cable:

- **Screen color** and **Screen color 2**: the wall's colors. Set a second color in the wall's inspector for big shows where colors run out; it falls back to the first color.
- **Port / circuit color**: the run's color on the maps.
- **Distro color**: the distro, converter or power distro the cable leaves from.
- **Phase color**: L1 black, L2 red, L3 blue.
- **Fiber core 1, 2…**: TIA-598 colors (blue, orange, green, brown, slate, white, red, black, yellow, violet, rose, aqua). Cat5e from an XD or converter carries the cores of its fiber, so a data label can show which fibers feed it.

Text set to **Auto** prints black or white, whichever reads better on what's behind it. A shape whose color comes from the cable is left off when the cable doesn't have that color (a power cable has no fiber cores).

## Printing

- **Cables:** pick the kinds of cable to print. Selecting a template sets these to its defaults. Narrow it down to some walls with the walls menu.
- **Labels per cable:** usually 2, one for each end.
- **Sheet:** the template's own sheet, any Avery preset, or **Label printer** for one label per page (Brady, Dymo, Zebra). A template that doesn't match the sheet's label size is scaled to fit, and the window says so. **Scale to … Size** in the template inspector resizes the design to match.
- **Print in:** Color, Grayscale, or Black and White. Black and White is for thermal label printers: colored bands print white, small colored shapes keep a black outline, text is black (or white on black), fiber core dots show their core numbers, and the logo prints in gray. The design view follows this setting, so you can check it before printing.
- **Start at label:** skips labels already used on a part-used sheet.
- **Print label outlines:** draws each label's edge. Useful on plain paper; leave it off on label stock.

| Color | Black and White |
|---|---|
| ![Cable Flag in color](images/v13-labels-cable-flag.png) | ![Cable Flag in black and white](images/v13-labels-black-white.png) |

**Print…** prints at actual size, which label sheets need. Check that your printer's dialog shows 100% scale. **Export PDF…** saves the same pages.

**Export CSV…** writes one row per label with every field and color, for label software that does its own merge printing.

Lengths come from the 3D view and Project Settings. See [3D View and Equipment](3d-and-equipment.md). With cable lengths off, `{length}` prints nothing.
