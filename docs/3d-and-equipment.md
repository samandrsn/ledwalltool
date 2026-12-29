# 3D View and Equipment

The **3D** tab shows the whole set: every wall where it stands, plus the processors, distros, converters and power distros that feed it. Where the gear sits sets how long each cable is.

![3D view of the Novastar concert stage](images/v13-3d.png)

## Moving around

- **Orbit:** drag in empty space. Scroll or pinch to zoom.
- **Front, Rear, Top, Side, Fit** frame the set from each side. Rear is the build side.
- **Color:** show walls in their own colors, or color the panels by data run or power circuit.
- **Show:** turn run paths, equipment, cable routes, length tags and the 1.8 m person for scale on or off.

## Where positions are measured from

Every X / Y / Z is measured from the **0, 0, 0** mark on the floor, shown with arrows: **X** (red) runs to the audience's right, **Y** (green) is up, and **Z** (blue) points toward the audience. The floor grid is in 1 m squares, or 1 ft squares when the project is in feet, with a brighter line every 5 m or 10 ft.

- **Walls:** the position is the wall's bottom-left front corner as seen from the audience. Select a wall to see it as a yellow **Position point** dot.
- **Gear:** the position is the center of its base.

## Equipment

Processors, distros (XD, CVT and so on) and fiber converters appear by themselves for whatever the project uses:

- Processors start 5 m behind the set, side by side.
- Each distro or converter starts 1 m behind the wall where most of its runs begin.
- One power distro is there from the start and feeds every wall.

Gear at its default spot follows the walls when you move them. Once you drag a piece of gear, it stays where you put it.

- **Click** gear or a wall to select it. The inspector shows its position and its cables.
- **Drag** gear across the floor. It snaps to 0.25 m (6″ in imperial); hold ⌘ for free movement.
- **⌥-drag** raises or lowers it, for gear on a truss or deck.
- **R** turns it 15° and **⇧R** turns it back. **⌫** sends a processor, distro or converter back to its default spot, and deletes a power distro you added.
- You can also type the position in the inspector: across (X), height (Y) and up/downstage (Z).

A selected free-standing wall can be dragged the same way. Walls attached to another wall move with their parent.

### Power distros

Add more with **Add ▸ Power Distro** (or **Add Gear ▸ Power Distro** in the 3D toolbar). In its inspector, tick the **Walls fed** that each one powers. A power distro with nothing ticked feeds every wall no other distro claims. Power cables are measured from the distro that feeds their wall.

**Add Gear ▸ Other Equipment** places a plain box with a name, for anything else you want in the picture (a media server rack, a camera position).

## Cable lengths

Every home run, backfeed, fiber, trunk, power circuit and Socapex multicable gets a length:

1. The route from the gear to the run's first panel, going straight across, then back, then up or down.
2. Plus **Slack** (10% to start) and a **Service loop** at each end (1 m to start).
3. Rounded up to the next **stock length**: 3, 5, 10, 15, 25, 50, 75, 100, 150, 200, 250 and 300 ft for Cat5e, or the metric equivalents. Set your own stock list per cable type in **Project Settings ▸ Cable Lengths**.

To override a length, type it in the gear's inspector under **Cables**. Typed lengths are marked `*` on the drawings and ✎ in 3D, and the pull list says which lengths were typed. Clear the field to go back to the estimate. **Clear Typed Lengths** in Project Settings resets them all.

Turn **Estimate cable lengths** off to leave lengths off the drawings, the pull list and the labels.

## On the drawings

Data and power sheets show the gear above each wall, in the order it sits along the wall. Each port gets a circle over its first column, with the cable length and a lead down to the first panel. The 2D map shows the same strip. Turn it off in the export window with **Distros and cable lengths above maps**.

| | |
|---|---|
| ![Data map with distros and cable lengths](images/v13-sheet-distros.png) | ![2D map with the distro strip](images/v13-map-distros.png) |

## Room models

**Import Room…** loads a SketchUp export (COLLADA .dae, OBJ or USDZ) so you can see the set in the venue. **Room** sets the model's units, offset, rotation and opacity.

## Snapshot

**Snapshot** saves the current view as a PNG.
