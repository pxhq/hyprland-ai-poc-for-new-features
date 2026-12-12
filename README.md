# Hyprland POC: output insets, a bar that lives in a margin, and layers above the cursor

> **Honesty notice.** The code, the config and this README were written by
> Claude (Anthropic's Claude Opus 5.5), an AI. The ideas and the use cases come
> from a human (the repository owner). He watched most tests in a VM and
> reported what he saw; the others were run and checked by Claude with scripts,
> as marked in the table of tests. This is a throwaway proof of concept,
> made as a demonstration. It is not a pull request and will not
> be maintained.

Patch against **Hyprland v0.57.2**: 20 files, +353 / −25 lines.

This branch holds the latest version. Older ones are kept on their own branches:

- [`third-iteration`](https://github.com/pxhq/hyprland-ai-poc-for-new-features/tree/third-iteration):
  the same, without the colour of the margins, the free placement in a margin,
  and the check of insets that are too large;
- [`second-iteration`](https://github.com/pxhq/hyprland-ai-poc-for-new-features/tree/second-iteration):
  insets and `in_insets` only;
- [`first-iteration`](https://github.com/pxhq/hyprland-ai-poc-for-new-features/tree/first-iteration),
  quicker and dirtier: `above_cursor` was only on or off, and it forced the
  software cursor on the whole output.

## What it adds

### `insets`: black margins per output

```lua
hl.monitor({ output = "DP-1", mode = "1920x1080", insets = { top = 20, right = 0, bottom = 30, left = 50 },
             insets_color = "#374151" })
```

- Each edge can be set on its own, 0 or more.
- `insets_color` is the colour of the margins, black by default. It uses the
  colour type of Hyprland (`#rrggbb`, `rgb(…)`, …). Alpha is ignored.
- Insets that leave no room for the desktop are refused: Hyprland ignores
  them and shows its error overlay, until the config is reloaded.
- The output keeps its native mode. Hyprland draws the whole desktop in the
  smaller rectangle that is left, without scaling, then paints the margins
  black before the frame goes to the screen.
- This is different from the driver's underscan, which scales down the whole
  image. Here the compositor does the work, so it does not depend on the driver.
- For Hyprland, the output is just smaller, so windows, fullscreen, popups, the
  cursor and drag-and-drop all stop at the edge, with no code for each of them.
- The hardware cursor is kept. Its plane is moved by the insets. Near an edge
  that has a margin, the cursor is painted instead, so it is cut at the edge
  like at the edge of the screen. Near an edge without a margin, it stays on
  the plane.
- Absolute pointers (tablets, the mouse of a VM) cover the whole image,
  margins included, as the user sees it. A position in a margin goes to the
  nearest edge of the desktop.

### `in_insets`: a layer drawn in a margin

```lua
hl.layer_rule({ match = { namespace = "^my-bar$" }, in_insets = true })
```

- The margin of an edge runs along the desktop only: the corners belong to no
  edge, and stay empty.
- The layer is placed in the margin of the edge it is anchored to, as any layer
  is placed on an output: its anchors, size and margins apply inside that
  margin. It never leaves it: a layer that asks for more is cut to the margin.
- It reserves nothing: the desktop is already smaller.
- It is drawn over the black of the margin, and cut at its edge.
- The pointer never enters a margin, so the layer cannot be clicked. It is
  meant for look-only layers, like an indicator bar.
- If its edge has no margin, it is a normal layer again.
- It is off by default.
- While the session is locked, it is drawn only if the layer also has the
  existing `above_lock` rule (1 or 2). The pointer still never reaches it
  (keyboard focus on the lock screen was not checked).

```lua
hl.layer_rule({ match = { namespace = "^my-bar$" }, in_insets = true, above_lock = 1 })
```

### `above_cursor`: a layer on the desktop that nothing goes over

```lua
hl.layer_rule({ match = { namespace = "^my-widget$" }, above_cursor = 2 })
```

| Value | The cursor | Clicks |
|---|---|---|
| 0 (default) | Goes over the layer, as for any layer | Reach the layer |
| 1 | Passes under the layer, and is hidden there | Still reach the layer |
| 2 | Cannot enter the layer | The pointer never gets there |

- With 1 or 2, the layer is drawn after everything else: the cursor, the drag
  icon, the popups of other layers and the closing fade of menus pass under it.
- Its own popups (its menus) are not: they are drawn with the other popups,
  under the cursor, so the cursor can be seen in them.
- With 1, a layer that should let clicks go through to the window below can
  set an empty input region, as usual in Wayland.
- With 2, a relative move stops at the edge of the layer, one axis at a time:
  the pointer slides along the layer and never jumps over it, even when it
  moves fast. A position inside the layer coming from an absolute device or a
  warp goes to the nearest edge of the layer that is on an output.
- Only shown layers count: a layer hidden by a fullscreen window (a `top`
  layer) or faded out is not an invisible wall.
- With 2, the layer is a wall on purpose: a layer as wide as the output, in the
  middle of it, would cut the output in two for the pointer.
- The cursor is painted only when its image touches such a layer (or a
  margin); everywhere else, the hardware cursor is kept.
- It has no effect while the session is locked, and on `in_insets` layers.
- To stay over fullscreen windows too, the layer should be on the `overlay`
  layer: `top` layers are hidden by fullscreen windows, as before.

## Screenshots

Taken in the test VM, on output `Virtual-1`: mode 1280×800, insets top 20,
bottom 30 and left 50, so the desktop is 1230×750. They were captured from the
host, around the VM window, at about 88 % of the real size. The notes under
each image were added afterwards. They were taken on the second iteration:
the bar still covered the top-left corner then.

![The red menu opens above, exactly where asked, and is cut at the top edge of the desktop; the bar stays whole](media/bar-in-margin-menu.png)

The test app (`tools/menu-test/`) opens two kinds of menus (xdg popups):

- **green, the normal case**: the app lets the compositor move its menu (flip,
  slide) when it does not fit;
- **red, a rare case**: the app forbids any move. xdg-shell allows it; it is
  even the default ("The default adjustment is none", `set_constraint_adjustment`).
  Real toolkits allow moves: GTK popovers, for example, ask for flip and slide.

![YouTube in fullscreen: the video fills the desktop and the bar stays](media/bar-in-margin-fullscreen.png)

## How the patch works (short)

- `CMonitor::m_pixelSize`, the size the desktop is drawn at, is reduced by the
  insets. The swapchain size still comes from the mode (`Monitor.cpp`).
- In `CHyprOpenGLImpl::end()`, the final copy to the output buffer is moved by
  the left and top insets, and the margins are cleared to `insets_color`. Then
  the `in_insets` layers are drawn where they were placed, cut at their margin
  (while the session is locked, only those with `above_lock`). The frame
  damage sent to the output is moved the same way (`OpenGL.cpp`, `Renderer.cpp`).
- `in_insets` layers are skipped by the normal pass and by the hit tests. In
  `arrangeLayerArray()`, the normal placement code places them with their
  margin as bounds, then cuts them to it, and they reserve nothing.
- `insets_color` is a field of the monitor rule. A change of colour only is a
  soft change of the rule. In `CMonitor::applyMonitorRule()`, insets that leave
  a desktop of 0 px or less are ignored, with an error.
- The cursor: `getCursorPosForMonitor()` adds the insets. In `CPointerManager`,
  a cursor that would reach a margin switches to the painted cursor, and back
  to the plane when it leaves.
- `warpAbsolute()` maps absolute devices on the whole images, margins included.
- Outputs with insets block direct scanout.
- `above_cursor` layers are skipped by the normal pass and drawn once after the
  software cursor (`renderAboveCursorLayers()`, `Renderer.cpp`). Their popups
  stay in the normal popup pass. In
  `CPointerManager`, the check that switches to the painted cursor near a
  margin also looks at these layers. With the value 2, `move()` clips the
  motion against their boxes, and `warpTo()` pushes a position out of them.

## Try it

```sh
git clone --branch v0.57.2 --recurse-submodules https://github.com/hyprwm/Hyprland
cd Hyprland
git apply /path/to/hyprland-poc.patch
make release
./build/Hyprland
```

Demo config, in `config/`: Hyprland (Lua), Quickshell (a purple bar with a
clock, namespace `poc-bar`, in the top margin, and still shown while the
session is locked) and kitty (blue background, to tell it from the
bar). The output names `Virtual-1` and `Virtual-2` are specific to the test VM.
The main key is ALT, because the host desktop keeps SUPER.

- `config-v1-overlays/`: an earlier attempt with an unpatched Hyprland and
  config only (black Quickshell bands). It shows the limits: windows are still
  drawn under the bands, and the cursor goes into them.
- `tools/menu-test/`: a small Quickshell window with two buttons that open a
  popup. The green one opens above its button, and the compositor may move it.
  The red one opens on the side chosen with the arrows, and the compositor may
  not move it.
- `tools/settings-test/`: a small Quickshell window to change, live, the insets
  of `Virtual-1` (one box per edge, presets, and a preset that Hyprland must
  refuse) and their colour, and to show test bars on the bottom, left and right
  edges. It shows the command sent, the answer of Hyprland and the size of the
  desktop. "Reset" reloads the config.
- `tools/cursor-modes-test/`: three overlay layers in the middle of the first
  output, one per value of `above_cursor` (grey 0, orange 1, blue 2). Each
  counts the clicks it gets. Their rules are in the demo config.
  `layer-menu.qml` adds an orange layer (value 1) that keeps a green menu open.

## What was tested

All tests were run in an Arch Linux VM (QEMU/KVM, virtio-gpu with 3D, SPICE).
**Nothing was tested on real hardware.** In the last column, *human* means the
repository owner watched the test; *script* means Claude ran and checked it
with scripts in the VM (`hyprctl`, debugfs, fake input devices), and no human
watched it.

### Latest changes (colour, free placement in a margin, insets too large)

One output, 1280×800, insets top 20, bottom 30 and left 50. The tests of the
third iteration below were not run again, except the ones in this table.

| Test | Result | Checked by |
|---|---|---|
| Six `in_insets` test layers: full width on the top, asking for 60 px in the 30 px bottom margin, on the left edge, 200 px centred, 150 px on the right with a margin of 40 px, pushed out of its margin | Each where expected (`hyprctl layers`), the corners empty, the desktop still 1230×750 with nothing reserved | script, then human (screenshot, positions measured on it) |
| An `in_insets` bar whose edge has no margin (top inset set to 0) | It is a normal layer: on the desktop, and the cursor goes over it | human |
| `insets_color` as `rgb(…)`, as `#rrggbb`, and an invalid name | The first two are accepted, the third one gives a clear error. Changing only the colour does not change the desktop | script |
| Colour of the margins, from the settings app (swatches and a typed code) | The whole frame takes the colour | human |
| Insets that leave no desktop (top 400 + bottom 400) | Ignored: the desktop is 1280×800 and the error overlay is shown. It goes away with "Reset" | script, then human |
| Session locked by the small test client, with the demo bar and the three test bars of the settings app (all `poc-bar`, so `above_lock = 1`) | They all stay in their margins during the lock | human |

### Third iteration (`above_cursor`)

One output, 1280×800, insets top 20, bottom 30 and left 50. Test layers from
`tools/cursor-modes-test/`.

| Test | Result | Checked by |
|---|---|---|
| `above_cursor` 0, 1 and 2, with the mouse | 0: the cursor is over the layer, clicks counted. 1: the cursor is hidden under it, cut at its edge, clicks counted. 2: the cursor cannot enter from any side, slides along the edges, and fast moves do not cross | human |
| Warps into the layers (`hl.dsp.cursor.move`), 6 positions | Pushed to the nearest edge of layer 2 (left, right or top); unchanged in layers 0 and 1 | script |
| A `top` layer with `above_cursor = 2`, hidden by a fullscreen window | No invisible wall while hidden; the overlay layer 2 still blocks; it blocks again when the fullscreen ends | script |
| Drag icon (GTK 4 test app) | Passes under layers 1 and 2; with 2, only the icon goes under, the pointer stays out | human |
| Window menus opened under the layers | Drawn under the three layers. The closing fade of a menu goes over layer 0, as in unpatched Hyprland, and under layers 1 and 2 | human |
| Menu opened by a layer with the value 1 (`layer-menu.qml`) | The cursor is seen over the menu, and is still hidden under the layer | script |
| Fullscreen (Firefox, F11) | The three overlay layers stay in front | human |
| Cursor plane (\*), 13 checks | On the plane far from the layers and over layer 0; painted over and next to layers 1 and 2, and when its image enters the bottom margin | script |
| Session locked by a small test client (Quickshell `WlSessionLock`, not hyprlock) | The three layers are hidden. The `in_insets` bar of the demo config (with `above_lock = 1`) stays in its margin during the lock | human |
| Margins and the bar in the top margin, after the changes | Unchanged | human |
| Screenshot taken inside the session (`grim`) | Shows the three layers, and the cursor cut under layer 1. Desktop only, without the margins | script |

### Second iteration (insets and `in_insets`)

Run on the second iteration, with two outputs: 1280×800 and 640×480. The code
these tests use did not change in this iteration, except the switch to the
painted cursor, which was tested again above.

| Test | Result | Checked by |
|---|---|---|
| 8 inset settings (none, one edge, each edge, unequal), changed live with `hl.monitor` | Right desktop size; bar, cursor in the middle and at the 4 edges as expected | script |
| Mode | Stays native (1280×800); the desktop is 1230×750, with no scaling and sharp text | human |
| Bars anchored at the bottom, left and right | Each in its margin. On an edge with no margin, a normal layer. A bar asking for 60 px gets the 30 px of its margin | script |
| Cursor plane (\*) | Moved by the insets; painted near an edge with a margin; stays on the plane near an edge without | script |
| Drag icon | Cut at the edge of the desktop, above the bottom bar. Against the top bar: seen only with a local change that is not in this patch | human |
| Red menu that may not be moved | Cut at the edge of the desktop; the bar stays whole | human |
| Opening and closing menus next to the bar | The bar does not change: by eye, and in a screen recording of its area (the frames are identical) | human, then script for the frame comparison |
| YouTube fullscreen in Firefox | Bar and margins stay visible, with no hook in the config | human |
| Session locked by a small test client | A bar without `above_lock` is hidden; a bar with `above_lock = 1` stays in its margin | human |
| Absolute pointers: a fake absolute mouse and a fake tablet pen (uinput), 8 points each | All within 1 px, margins included | script |

(\*) virtio-gpu hides its cursor planes from atomic clients that do not set
`DRM_CLIENT_CAP_CURSOR_PLANE_HOTSPOT`, and aquamarine does not set it. So in
this VM, Hyprland always paints the cursor, patch or not. The cursor plane was
tested with `AQ_NO_ATOMIC=1`.

## Known limits of this POC

- Rotated outputs (transform): insets are ignored, with an error in the log.
- Only the main surface of an `in_insets` layer is drawn: no subsurfaces, no
  popups, no animations or effects.
- Each commit of an `in_insets` layer damages the whole output.
- The margins are repainted and sent as damage on every frame. It is simple,
  but does a bit of extra work.
- A screen shader set by the user is not applied to the margins and to
  `in_insets` layers: they are drawn after it.
- A tiny margin with a scale above 1 can round to a layer size of 0.
- A tablet mapped to one output, with a margin on the side of a neighbouring
  output, may move the cursor onto that output. Absolute devices need the whole
  images side by side, while relative mice need the desktops to touch.
- Touch screens: `Touch.cpp` has its own mapping, not changed. Not tested.
- Right after `hl.monitor` is applied again, the cursor stays painted until the
  next move. Probably because the patch only checks whether the cursor touches a
  margin when the cursor moves (read in the code, not checked).
- `hyprctl monitors` shows the reduced size as the resolution and does not
  show the insets.
- Insets that leave a desktop of only a few pixels are accepted.
- `above_cursor = 2` blocks the box of the layer, not its input region, and not
  its popups.
- A popup that overlaps an `above_cursor` layer (its own or another one) is
  drawn under it.
- When an `above_cursor` layer appears or moves under a cursor that does not
  move, the cursor stays on the plane, over the layer, until its next move
  (same check as for the margins, read in the code).
- Each pointer motion looks at all the layers of all outputs. Cheap with a few
  layers; not measured.
- With the value 2, a layer that covers its whole output cannot push the
  pointer out, and a layer on an output that is turned off (DPMS) still blocks
  (read in the code).
- `above_cursor` was tested with one output only, and not with pointer
  constraints (games that lock or confine the pointer).
- Only scale 1 was tested. Insets are in output pixels.
- No unit or `hyprtester` tests, and no wiki page.
- Not tested: real hardware, multi-GPU, HDR, screen sharing, mirrored outputs,
  a real lock screen app such as hyprlock.
