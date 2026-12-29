<p align="center">
  <img src="docs/images/icon.png" width="128" alt="LED Wall Tool icon">
</p>

<h1 align="center">LED Wall Tool</h1>

<p align="center">
  Plan LED wall data and power before load-in, from one wall to a full arena set.<br>
  A native macOS app for touring and event video crews.
</p>

<p align="center">
  <a href="../../releases/latest"><b>Download for macOS</b></a> ·
  <a href="docs/getting-started.md">Getting Started</a> ·
  <a href="docs/README.md">Documentation</a> ·
  <a href="LICENSE">MIT License</a>
</p>

<p align="center"><b>Version 1.3.2</b>: a clear 0, 0, 0 point in the 3D view, so you can tell what positions are measured from. <a href="#whats-new-in-132">See what's new</a>.</p>

<p align="center">If it's saved you some time, you can <a href="https://buymeacoffee.com/samandrsn">buy me a coffee</a>. Never expected, always appreciated.</p>

![A curved center wall split across three processors, with auto-wired data runs](docs/images/app-data.png)

## What's new in 1.3.2

### Where 3D positions are measured from

The 3D view now marks **0, 0, 0** on the floor, with arrows for **X** (to the audience's right), **Y** (up) and **Z** (toward the audience). Every position in the app is measured from that point. Select a wall and a yellow **Position point** dot shows the corner its X / Y / Z refer to: the bottom-left front corner, as seen from the audience. Gear is measured to the center of its base.

The position fields now read **Across (X)**, **Height (Y)** and **Downstage (Z)** for both walls and gear, with a note under them saying where they're measured from. The floor grid is in 1 ft squares when the project is in feet (1 m in metric), with a brighter line every 10 ft (5 m) and through 0, 0, 0. See [3D View and Equipment](docs/3d-and-equipment.md#where-positions-are-measured-from).

## What's new in 1.3.1

### Rigging hardware

Each wall has a **Rigging Hardware** section in the inspector for ground stack bases, flying bumpers, braces and the like. Give it a name, how often it repeats (one every so many columns, always including both ends), how many pieces per spot and the weight, or type the exact columns. The count goes in the parts list, the weight goes into the wall and show totals, and every attach point gets a lettered tag on the bottom row (ground stacked) or top row (flown) in the 2D map's Structure layer and on the Structure & Build drawings.

### Split a wall inside one canvas

**Split Wall ▸ Inside One Canvas** cuts a wall into 2–4 pieces that stay on the same processor, each at its own spot on the canvas. Handy when a tall wall like 1200×2880 doesn't fit a 2160 canvas but the processor has the pixels. Data, ports and paperwork still treat it as one wall.

### Feet and pounds everywhere

With **Feet / pounds** picked in Project Settings, weights show in pounds and you type them in pounds (panel weight, extra per panel, rigging), and wall and room positions in the 3D inspector are in feet. Drawings and the parts list follow along too. Panel sizes stay in mm, since that's what the spec sheets use.

### Also

- NovaStar H5, one entry per sending card: H_20xRJ45, H_16xRJ45+2xfiber and H_4xfiber.
- Double-clicking a `.ledwall` file in Finder (or dropping it on the Dock icon) opens it.
- A **What's New** window after each update, and any time from **LED Wall Tool ▸ What's New**.

## What's new in 1.3

### Cable labels

**Export ▸ Cable Labels…** (⇧⌘L, or the tag button in the toolbar) prints a label for every cable on Avery sheets (5160, 5161, 5162, 5163, 5164, 5167, 5195, L7160, L7163, L7651) or one per page for a label printer. The port, screen, distro, length and fiber cores are filled in from the project. Every color can follow the cable: the background in the screen color (with a second screen color for big shows), the inner box in the port color, the distro color, the phase color, or the fiber core colors as dots.

Start from a built-in template (Cable Flag, Distro Strip, Simple Wrap, Power Circuit, Fiber Trunk) or draw your own: add text, boxes, circles, lines and your company logo (set once per project; the company name prints when there's none), drag and resize them, and type fields like `{port}`, `{wall}` and `{length}`. Print in color, grayscale, or black and white for thermal label printers. Pick which cables to print, how many labels each, and where to start on a part-used sheet. Save templates to the project or to **My Templates** for every project. **Export CSV** gives the same fields and colors to other label software. See [Cable Labels](docs/labels.md).

![Label designer with the Distro Strip template](docs/images/v13-labels.png)

| | |
|---|---|
| ![Cable Flag labels on an Avery 5160 sheet](docs/images/v13-labels-cable-flag.png) | ![The same labels printed in black and white](docs/images/v13-labels-black-white.png) |
| **Cable Flag** in color. | The same sheet in **black and white**. |

### 3D view, with your gear in it

The 3D tab is back, rebuilt. Processors, distros, fiber converters and power distros now have a place in the set. They start behind the wall they feed, and you drag them across the floor (⌥-drag raises them, R rotates). Click a wall or a piece of gear to select it. Front, Rear, Top and Side views, run paths, cable routes and length tags can each be turned on or off. Add power distros from **Add ▸ Power Distro** and pick which walls each one feeds. See [3D View and Equipment](docs/3d-and-equipment.md).

![3D view of the Novastar concert stage with a power distro selected](docs/images/v13-3d.png)

### Cable lengths

Every cable gets a length, measured from where its gear sits to the first panel of its run, plus slack and a service loop at each end, then rounded up to your stock lengths. Type a length in the gear's inspector to override the estimate, or turn lengths off in **Project Settings**. Lengths show on the cable schedule, the pull list and the labels.

### Novastar and Brompton demos

**File ▸ Open Demo Project** now has four more sets: a simple single wall and a large multi-input, multi-screen show for Novastar and for Brompton, with gear placed and cable lengths. They're also in [docs/samples](docs/samples).

### Distros on the drawings

Data and power sheets and the 2D map show each distro, converter or Socapex breakout above the wall, with a circle per port at its start column, its cable length and a lead down to the first panel. Turn it off with **Distros and cable lengths above maps** in the export window.

| | |
|---|---|
| ![Data map with the distro strip and cable lengths above the wall](docs/images/v13-sheet-distros.png) | ![2D map with XD distros above the center wall](docs/images/v13-map-distros.png) |
| **Data map** with distros, ports and lengths. | The same strip on the **2D map**. |

## What's new in 1.2

### My Panels

Type in any panel from its spec sheet with **New Custom Panel…**, then **Save to My Panels**. Saved panels live on your Mac and sit at the top of the panel menu in every project. Share them with your crew through **Export ▸ Export My Panels…** and **Import into My Panels…**.

### Inputs, not just media servers

**Media Servers** are now **Inputs**. Pick a type for each one: media server, computer, switcher or router, SDI source, or other. Only media servers get a mosaic desktop; a laptop, switcher or SDI feed starts as a single output and each of its outputs is its own signal, and the drawings, checks and comp slices label SDI feeds as SDI 1, SDI 2. Older projects open with their media servers as before.

### About, updates and disclaimer

**LED Wall Tool ▸ Check for Updates…** looks for a newer release on GitHub, and the app checks quietly once a day at launch. The check is an anonymous request to GitHub's public releases API: no account, token or cookies, and nothing about you or your projects is sent. The About window shows the version and the disclaimer, which also appears once on first launch.

### More panels and processors

- **THOR** Element, Terra (2.6 and 3.1, both cabinet sizes) and Slate 3.9, and **ReveLux** Marvel, Starlight and Cinepaper, all from the manufacturers' spec sheets. They replace the old placeholders.
- **Artfox** Flex Pro (P1.9 to P3.9, 500×500 and 500×1000 "L") and Smart Pro panels, plus the **V-WiFi240s**, VP6-4K and VP10-4K processors. Artfox publishes no power figures for its rental panels, so those watts are estimates and the panels say **power estimated** until you enter your own.
- **Imagine Screens** Variant (2.5, 2.9, 3.9), Studio HD4k and Variant HD4k.
- **Colorlight** X2, X4e, X8m, X16 and Z6 PRO-G2 with fiber main and backup.
- Every other panel is now checked against a spec sheet: ROE Black Onyx BO2/BO3, Black Marble BM4 (corrected to its real 609.6 mm tile, 128×128, 280 W), Absen A3 Pro (135/45 W), Unilumin UPAD III 2.6 and UPAD IV 3.9.

## What's new in 1.1

Version 1.1 is built from crew feedback: planning data runs and cable pull lists for NovaStar systems, and wiring power the way it's actually run.

### Your own processors, and the full NovaPro UHD

- **NovaPro UHD** is built in: 16 Gigabit outputs, 10.4 million pixels, and NovaStar's 320,000 px per port at 10- and 12-bit. Also new: VX400/600/1000/2000 Pro and VX16s.
- **Processor profiles** work like panel types. Set the Ethernet port count (or distro trunks), total pixel capacity, pixels per port, max input and optical outputs, then share profiles as JSON with **Export ▸ Export / Import Processor Profiles**. No more fixed 8-port Custom processor.
- **Per-mode port capacity**: add exact pixels-per-port for a frame rate, bit depth and receiving card. When the project matches, that figure is used as-is.

![Processor profile with per-mode port capacity](docs/images/v11-processor-profile.png)

### Fiber and Cat5e, counted separately

Turn on **Fiber to CVT10** for a processor with optical outputs. OPT 1 carries Ethernet ports 1–8 and OPT 2 carries 9–16; **Run backup fiber** adds OPT 3 and 4 as their backups, not extra capacity. Each data run shows its converter and port, and the cable schedule, BOM and new **Cable Pull List (CSV)** list fiber main, fiber backup, Cat5e home runs and Cat5e backfeeds on their own lines.

### Backfeed labels

With **Redundant backfeed** on, every data run's last panel carries a dashed **BF** tag naming its backup port (1-P1 backfeeds from 1-P9). The tags appear on the 2D map, the data sheets, the run legend and the cable schedule.

![Backfeed tags and CVT10 ports on a NovaPro UHD wall](docs/images/v11-backfeed-fiber.png)

### 2-fers, 3-fers, 4-fers and Socapex

- Pick a **Fer** for a whole wall, or right-click **one circuit** to fer just that one. Legs are labelled IL-C3a, IL-C3b, and the panel's power-link limit applies per chain.
- Turn on **Socapex** in Project Settings to group each wall's circuits six to a multicable. Positions like **IL-S1 · 4** appear under each home run, and the BOM counts multicables, breakouts and fers.

| | |
|---|---|
| ![A 2-fer on one circuit](docs/images/v11-fer-one-circuit.png) | ![Power sheet with 2-fer legs and Socapex positions](docs/images/v11-sheet-power-fers.png) |
| **A fer on one circuit.** IR-C1 split into two chains. | **Power sheet.** Fered legs, phases and Soca positions. |
| ![Cable schedule with fiber, Cat5e, backfeed, Socapex and power](docs/images/v11-sheet-cable-schedule.png) | ![Bill of materials with converters, fiber and fers](docs/images/v11-sheet-bom.png) |
| **Cable schedule.** Every cable to pull, by medium. | **BOM.** Converters, fiber main/backup, Cat5e main/backfeed, Socapex, fers. |

### A bigger, honest catalog

Every Absen Polaris V10 pitch (1.9 to 4.8, standard, XL, Lite and outdoor Pro), ROE Carbon CB3/CB5/CB8 MKII and Black Pearl BP2 V2 now come straight from the manufacturers' spec sheets. Panels whose weight or power couldn't be confirmed (A3 Pro typical power, Black Onyx, Black Marble, UPAD III and IV 3.9, THOR placeholders) show **check specs** until you confirm them. UPAD IV 2.6 is corrected to 6.3 kg and 120 W.

## What it does

LED Wall Tool turns a set of walls, processors and inputs into the paperwork a crew needs on show day: data maps, power maps, build sheets, pixel maps and a content comp. It also checks that nothing is over capacity before you get there.

- **Many walls, many processors.** Lay out IMAG, center walls, headers and wings. Use as many processors as you need, named the way crews say them: processor **1**, distros **1A** and **1B**, port **1A-3**.
- **Brompton, Novastar and Colorlight built in.** Tessera SX40 with XD, S8 and S4; Novastar VX4S, VX6s, VX Pro series, VX16s, NovaPro UHD and UHD Jr, and COEX MX20/30/40 Pro; Colorlight X2, X4e, X8m, X16 and Z6 PRO-G2; Artfox V-WiFi240s, VP6-4K and VP10-4K. Panel library covers Unilumin UPAD, Absen Polaris (every pitch) and A3 Pro, Artfox Flex Pro and Smart Pro, Imagine Screens, ROE, THOR Element/Terra/Slate and ReveLux Marvel/Starlight/Cinepaper, plus your own saved panels.
- **Your own processors.** Build processor profiles with your own port count, pixel capacity and per-mode port capacity, and share them as JSON like panel types.
- **Fiber and Cat5e.** Run fiber from optical outputs to converters such as the CVT10, with main and backup fiber counted separately from Cat5e home runs and backfeeds.
- **Auto wiring, or wire it yourself.** Data and power runs are recommended automatically (N, S/zig-zag, Z, straight, U, C, center-out). Switch any wall to custom and drag runs by hand.
- **Split a wall any way.** Paint panels onto other processors: down the middle, the bottom two rows, a single column. Each piece gets its own runs, ports and canvas position.
- **Curves, corners and headers.** Concave and convex curves, per-hinge curve blocks, corner wings and tilted headers that follow the wall below.
- **Catch problems early.** Port pixel load, distro count, processor pixel capacity, input resolution, canvas fit, input outputs and circuit load are all checked, with the fix spelled out.
- **Power and weight.** Circuits sized to your breaker and derate, 2-fers to 4-fers, Socapex breakouts, amps at 120, 208, 230 and 240 V, three-phase balancing, feeder size and weight per wall and per column.
- **As-built drawing set.** Vector PDF with a title block, revisions and sheet numbers. Audience or rear (build side) views, distros and cable lengths above each map, backfeed labels, curve-block schedules, cable schedule, BOM and pixel maps, plus a CSV cable pull list.
- **Cable labels.** Avery sheets or a label printer, from built-in templates or your own, colored by screen, port, distro, phase or fiber core.
- **3D and cable lengths.** Place processors, distros and power distros in the set; every cable gets an estimated length you can override.
- **Content comp and mask.** Lay out the whole Resolume-style comp, then export a transparent mask, a labelled template and the output slice list.

## Screenshots

| | |
|---|---|
| ![Processors layer: painting panels onto processors](docs/images/app-processors.png) | ![Power map with circuits and phase legs](docs/images/app-power.png) |
| **Processors layer.** Paint any panels onto any processor. | **Power map.** Circuits sized to the breaker, with phase legs. |
| ![Processor input canvas with three walls placed](docs/images/app-processor-map.png) | ![Content comp with output slices](docs/images/app-comp.png) |
| **Processor Map.** Place each wall on a processor's input. | **Comp & Mask.** Build the whole comp and export a mask. |
| ![Resources view with port and distro meters](docs/images/app-resources.png) | ![Export window with a live preview of the drawing set](docs/images/app-export.png) |
| **Resources.** Every capacity check, port grid and amp total. | **Drawing set export.** Choose sheets, views and paper with a live preview. |

### Drawing set

| | |
|---|---|
| ![Data map, rear view, wall split across three processors](docs/images/sheet-data-rear.png) | ![Structure sheet with panel IDs and curve-block schedule](docs/images/sheet-structure.png) |

See a complete example: [demo drawing set (PDF)](docs/samples/demo-drawing-set.pdf).

## Download and install

1. Download **LEDWallTool-x.y.z-macOS.zip** from the [latest release](../../releases/latest).
2. Unzip it and drag **LEDWallTool.app** into **Applications**.
3. The first time, **right-click the app → Open → Open**. After that it opens normally.

Requires macOS 14 Sonoma or later. Runs natively on Apple Silicon and Intel.

> If macOS says the app "is damaged" or still won't open, run this once in Terminal:
>
> ```bash
> xattr -dr com.apple.quarantine /Applications/LEDWallTool.app
> ```
>
> The app is signed for local use but not yet notarized by Apple, which is why macOS asks the first time.

New to the app? Choose **File ▸ Open Demo Project** to explore a finished set: a mixed arena, plus a simple wall and a large multi-screen show for both Novastar and Brompton. They're also in [docs/samples](docs/samples) as project files. Then read [Getting Started](docs/getting-started.md).

## Documentation

- [Getting Started](docs/getting-started.md): your first wall, processor and drawing set
- [Data and Power Wiring](docs/wiring.md): patterns, custom runs, ports and circuits
- [Processors and Splitting Walls](docs/processors.md): naming, capacity, painting zones, input canvases
- [Comp and Mask](docs/comp-and-mask.md): building the content comp for Resolume and similar
- [Drawing Sets](docs/drawings.md): sheets, audience and rear views, title block and printing
- [3D View and Equipment](docs/3d-and-equipment.md): placing gear, power distros and cable lengths
- [Cable Labels](docs/labels.md): templates, fields, colors and printing on Avery sheets
- [Checks Reference](docs/checks.md): every error and warning, and how to fix it

## Build from source

You need Xcode 15 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
git clone https://github.com/samandrsn/ledwalltool.git
cd ledwalltool
xcodegen generate
open LEDWallTool.xcodeproj
```

The planning engine lives in `Packages/WallKit` (no UI) and has its own tests:

```bash
cd Packages/WallKit && swift test
```

| Path | What |
|---|---|
| `Packages/WallKit/Sources/WallKit` | Catalog, model, geometry, routing, analysis, comp and schedules |
| `LEDWallTool/Views` | Sidebar, inspector, 2D map, 3D view, processor map, comp, resources, export, labels |
| `LEDWallTool/App` | App, project store, drawing set and label renderers, exporters |
| `tools/make-icon.swift` | Draws the app icon |

## Known limits

- Catalog figures are typical published specs. The only estimates left are Artfox panel watts, which Artfox doesn't publish; those panels say **power estimated** until you edit them. Check panels and processors against current manufacturer data before a show.
- Cable lengths are estimates from straight, square routes (across, back, then up or down). Walk the real route on site and type over any that are off.
- NovaLCT and Brompton Tessera project export isn't in yet: both formats are undocumented and need sample files to build against.

## To be added based off of feedback

Done in 1.3.2:

- ~~Show what the 3D measurements are referenced from.~~

Done in 1.3.1:

- ~~Split walls inside a single processor's canvas.~~
- ~~Rigging: how much ground support to pull and which panels it attaches to.~~
- ~~Imperial units in the 3D view and sidebar instead of kg.~~

Done in 1.3:

- ~~Labels for cables, processors and distros on Avery sheets, with port and screen colors and fiber cores.~~
- ~~Place distros on the diagrams.~~ On the data and power sheets and the 2D map, positioned from the 3D view.
- ~~Finish the 3D view.~~ Rebuilt, with processors, distros and power distros you can place.

Still to come:

- Export NovaLCT and Brompton Tessera files (needs sample files).

Done in 1.2:

- ~~Let me add my own panels.~~ New Custom Panel, and a My Panels library shared across projects.
- ~~Media servers should be inputs: SDI, or a computer with one output.~~
- ~~Artfox Flex Pro P2.9L and V-WiFi240s (a 4-port processor), more Artfox lines, Imagine Screens panels and Colorlight processing.~~
- ~~Real specs instead of "check specs" placeholders.~~ Everything but Artfox panel power now comes from a spec sheet.

Done in 1.1:

- ~~Being able to add 2-fers (and 3/4fers) to power runs and soca breakouts.~~ Fers on a whole wall or a single circuit, and Socapex multicables with 6-way breakouts.
- ~~Backfeed labeling for data~~ BF tags on the last panel of each run, on maps, sheets and the cable schedule.
- ~~Add the full NovaStar NovaPro UHD (16 Gigabit outputs, 10.4 million pixels).~~
- ~~Create and import processor profiles like panel types, with settable port count, total pixel capacity and pixels per port, plus overrides per frame rate, bit depth and receiving card.~~
- ~~Separate fiber runs from Cat5e runs: OPT 1 carries ports 1–8 and OPT 2 carries 9–16, with OPT 3–4 as backups. Show fiber to the CVT10 and Cat5e from the CVT10 to the wall, counting main and backup separately.~~

Have a request? [Open an issue](../../issues).

## Disclaimer

LED Wall Tool is a planning aid. Its figures come from manufacturer specs and the values you enter, and can be wrong, so check every result and have qualified people verify power, rigging and data before a show. It's provided "as is", and the authors aren't liable for any loss from using it, including lost wages, time, revenue or equipment. Read the full [disclaimer](DISCLAIMER.md).

## License

LED Wall Tool is open source under the [MIT License](LICENSE). You're free to use it, change it and share it, including for paid work, as long as the copyright notice stays with it.

The archived web prototype in `archive/web-prototype` includes three.js, which has its own MIT license in `archive/web-prototype/app/vendor/three/LICENSE`.

Product names such as Brompton, Tessera, Novastar, Colorlight, Unilumin, Absen, Artfox, Imagine Screens, ROE, Revelux and Resolume are trademarks of their owners and are used only to describe compatible equipment.
