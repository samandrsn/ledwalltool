# Processors and Splitting Walls

## Naming

Processors are numbered **1, 2, 3…**. Distribution units are lettered per processor, so processor 1 feeds distros **1A** and **1B**. A data port reads **1A-3**: processor 1, distro A, port 3. Processors without distros (such as Novastar) use **1-P3**.

## Supported processors

| Vendor | Models |
|---|---|
| Brompton | Tessera SX40 with XD distros, S8, S4 |
| Novastar | VX4S, VX6s, VX400 Pro, VX600 Pro, VX1000 Pro, VX2000 Pro, VX16s, NovaPro UHD, NovaPro UHD Jr, COEX MX20, MX30, MX40 Pro, H5 (H_20xRJ45, H_16xRJ45+2xfiber or H_4xfiber sending card) |
| Colorlight | X2, X4e, X8m, X16, Z6 PRO-G2 (fiber, 2 main + 2 backup) |
| Artfox | V-WiFi240s (4 ports, sending card built in), VP6-4K, VP10-4K |
| Your own | Any processor, as a processor profile |

The **H5** is modular, so each LED sending card is its own processor: H_20xRJ45 (20 ports, 13.0 M pixels), H_16xRJ45+2xfiber (16 ports and 2 OPT, 10.4 M) and H_4xfiber (4 OPT, 20.8 M, shown as 32 ports). Ports carry 650,000 px at 8-bit and 320,000 at 10-bit. The H_4xfiber card's copy and backup modes aren't modeled.

Colorlight figures use 655,360 px per Gigabit port at 60 Hz, 8-bit. The Z6 PRO-G2's 8.8 million pixel total is from Colorlight's site; the X-series totals come from distributor spec tables, so check them against your unit's spec sheet or make a processor profile with the exact numbers.

## Processor profiles

A processor profile is your own processor definition, kept in the project like a panel type. Use one for a processor that isn't built in, or to correct a built-in model's figures.

- In the sidebar, click **+** beside **Processor Profiles**: start a blank profile or copy a built-in model.
- On a processor, pick **New Custom Profile…** in the Model menu, or click **Make Editable Profile** to copy its current model.
- Set the Ethernet port count (or distro trunks and ports per distro), total pixel capacity, pixels per port, max input, and the optical outputs and converter.
- Every processor using a profile updates when you edit it.
- **Export ▸ Export Processor Profiles…** and **Import Processor Profiles…** share profiles as JSON between projects and people. Right-click a profile to export just that one.

### Per-mode port capacity

Port capacity changes with frame rate, bit depth and receiving card. Under **Per-Mode Port Capacity**, add a row for each mode you know: frame rate, bit depth and receiving card (any can be left as "any") with the exact pixels per port. When the project's settings and the processor's **Receiving card** match a row, that figure is used as-is. Otherwise the base pixels per port is scaled for frame rate.

The NovaPro UHD and UHD Jr include Novastar's published 320,000 px per port at 10- and 12-bit.

## Fiber and converters

Processors with optical outputs (NovaPro UHD, UHD Jr, VX16s, Colorlight Z6 PRO-G2) can run fiber to converters such as the **CVT10**, then Cat5e from the converter to the wall. Turn on **Fiber to CVT10** in the processor's inspector.

- OPT 1 carries Ethernet ports 1–8 and OPT 2 carries 9–16. Only the outputs actually in use are counted.
- **Run backup fiber** adds OPT 3 and OPT 4 as backups for OPT 1 and OPT 2. They're listed and counted separately, and add no capacity.
- Data runs are labelled with their converter and port (for example **CVT10 1-1 · port 3**).
- The cable schedule, BOM and **Export ▸ Cable Pull List (CSV)** separate fiber (main and backup) from Cat5e (main and backfeed), and count converters.

For each processor set the input resolution (with presets), the number of XD distros (or let the app size them), redundant ports (halves usable ports), a port capacity override, and which media server output feeds it.

## Splitting a wall across processors

Big walls often need more ports, pixels or input than one processor has. Parts of a wall can go to other processors in any shape.

![Processors layer: center wall split three ways](images/app-processors.png)

1. Open the **2D Map**, pick the wall and choose the **Processors** layer.
2. Pick a processor under **Paint with**.
3. Drag across the panels it should drive.

Each processor's panels are tinted their own colour and labelled **S1, S2, S3…**. Dashed lines mark the borders. Paint with the wall's main processor to hand panels back.

Each section:

- gets its own auto-wired runs, so no run crosses between processors
- uses its own processor's port limit and port names (1A-…, 2A-…, 3A-…)
- gets its own spot on that processor's input canvas, placed in the first free space

For a quick even split, use **Split Wall** in the wall inspector (left/right into 2–4, or top/bottom into 2–3). Each section then has its own processor, canvas position and **Return to Main Processor** button in the inspector.

If a wall is too tall or wide for the canvas but the processor has the pixels, use **Split Wall ▸ Inside One Canvas** instead. The pieces stay on the same processor and each gets its own spot on the canvas, the way you'd map it in the processor. Wiring, ports and paperwork still treat it as one wall. **Merge Back Into S1** puts a piece back.

You can also right-click a data run in the bottom bar and choose **Move Run to Processor**.

## Processor Map

![Processor 4 input canvas](images/app-processor-map.png)

The **Processor Map** shows one processor's input canvas at a time, with every wall or section placed on it.

- Drag walls to position them. **Snap to panel grid** keeps them on whole panels.
- **Auto-Pack** arranges everything on the canvas, largest first.
- Zoom with the toolbar buttons or pinch. The fit button resets the view.
- **Export PNG…** saves a native-resolution pixel map for content creators.
- Below the canvas, a multi-output media server shows its mosaic desktop and which processor each output feeds.

## Inputs

An input is whatever sends video to a processor. Click **+** beside **Inputs** and pick a type:

| Type | Starts with | Typical use |
|---|---|---|
| **Media Server** | four 3840×2160 outputs in a 4×1 mosaic | Disguise, Resolume, Pixera and other multi-output playback |
| **Computer** | one 1920×1080 output | A laptop or playback machine with a single output |
| **Switcher / Router** | one 1920×1080 output | Program out of a switcher such as an ATEM or E2 |
| **SDI Source** | one 1080p59.94 SDI feed | A camera, converter or router feeding the processor over SDI |
| **Other** | one 1920×1080 output | Anything else |

Set each output's resolution and refresh rate. Mosaic columns and rows only apply to a **Media Server** with more than one output, since only a pro GPU (Quadro / RTX Pro) spans its outputs as one mosaic desktop. Every other input's outputs are separate signals. Each processor's **Input ▸ Fed from** picks the input and output that drive it. You can change an input's type later without losing its outputs.

## Resources

![Resources](images/app-resources.png)

The **Resources** workspace gathers every check in one place:

- **Checks:** every error and warning. Click one to jump to the wall or processor.
- **Processors & Distribution:** meters for ports, distros, pixel load and input use, plus a grid of every port showing its load.
- **Inputs:** outputs used and which processors they feed.
- **Walls and power:** size, resolution, weight and power per wall, and amps at every service voltage.
