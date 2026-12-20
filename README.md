# Hyprland POC: output insets, a bar that lives in a margin, and layers above the cursor

> **Honesty notice.** The code, the config and this README were written by
> Claude (Anthropic's Claude Opus 5.5), an AI. The ideas and the use cases come
> from a human (the repository owner). He watched most tests in a VM and
> reported what he saw; the others were run and checked by Claude with scripts,
> as marked in the table of tests. This is a throwaway proof of concept,
> made as a demonstration. It is not a pull request and will not
> be maintained.

> **Plugins (December 2026).** These features can now be tried without
> building Hyprland: two plugins for Hyprland 0.57.2, hyprunderscan and
> hyprontop, in [pxhq/hyprland-insets-plugins](https://github.com/pxhq/hyprland-insets-plugins).
> They were also written by Claude, and tested in a VM only.

Patch against **Hyprland v0.57.2**: 23 files, +417 / −41 lines.

This branch holds the latest version. Older ones are kept on their own branches:

- [`third-iteration-final`](https://github.com/pxhq/hyprland-ai-poc-for-new-features/tree/third-iteration-final):
  the version first linked in the discussion. Same features, before the
  changes listed in "What changed in the fourth iteration";
- [`third-iteration`](https://github.com/pxhq/hyprland-ai-poc-for-new-features/tree/third-iteration):
  the same, without the colour of the margins, the free placement in a margin,
  and the check of insets that are too large;
- [`second-iteration`](https://github.com/pxhq/hyprland-ai-poc-for-new-features/tree/second-iteration):
  insets and `in_insets` only;
- [`first-iteration`](https://github.com/pxhq/hyprland-ai-poc-for-new-features/tree/first-iteration),
  quicker and dirtier: `above_cursor` was only on or off, and it forced the
  software cursor on the whole output.

## What changed in the fourth iteration

The features are the same. The patch was made simpler and lighter, and some
bugs were fixed:

- A commit of an `in_insets` layer no longer damages the whole output. It only
  schedules a frame: the margins and their layers are repainted at every frame
  anyway, so the desktop is not drawn again.
- The margins and the `in_insets` layers are drawn by one function,
  `CHyprOpenGLImpl::renderInsets()`, at the end of `end()`. The margins are
  cleared with a scissor, as `CClearPassElement` does, and the render state no
  longer needs to be saved and restored by hand.
- One helper, `CMonitor::logicalBoxWithInsets()`, replaces three computations
  of the same box.
- **Fixed:** absolute devices (tablets, the mouse of a VM) could put the
  pointer inside an `above_cursor = 2` layer; only warps had been tested.
  `warpAbsolute()` now pushes it out too, with the same code as `warpTo()`
  (`CPointerManager::outsideBlockingLayers()`).

Then the patch was reviewed by Claude and by two other AI models, Mistral
Large 4 and GLM 5.3 (through Mistral's Vibe CLI). The findings that reading
the code confirmed are fixed:

- **Fixed, from reading the code only, not tested:** the damage sent to the
  output was moved by the insets twice, so a strip of the desktop as wide as
  the left inset and as tall as the top inset was never reported as damaged.
  On a screen that relies on this damage, it could keep an old image. The
  published version had this bug too. The test VM does not show it, so the
  fix could not be checked there.
- **Fixed:** a transform given later to an output with insets (a soft change
  of the rule) skipped the check that refuses insets with a transform. Now a
  change of transform on an output with insets applies the whole rule again.
- **Fixed:** with two `above_cursor = 2` layers that overlap, a warp could
  leave the pointer inside one of them.
- **Fixed:** `above_cursor` layers closed at once, without the fade out of
  other layers.

Then the published patch was reviewed again by another AI model, from its code
(it did not build or run it). Seven of its eight findings were right; the
other one was about negative insets, which already count as 0. They are now
fixed, or written in "Known limits":

- **Fixed:** with `above_cursor = 2`, a fast diagonal move that started near a
  corner of the layer, outside it, could cross the layer: each axis was
  stopped only when the pointer was already in front of the layer. Now a move
  stops at the first edge of the layer that it crosses.
- **Fixed:** touch screens were mapped on the desktop only, so a touch landed
  off by the insets. They are now mapped on the whole image, margins included,
  like tablets. A touch in a margin goes to the nearest edge of the desktop.
- **Fixed, from reading the code only, not tested:** a commit of an
  `in_insets` layer still damaged the outputs next to its margin. It now only
  schedules a frame.
- **Fixed:** an `in_insets` layer that its own margins push out of its margin
  got an empty box, so it never got a configure event, and its client waited.
  It now keeps its size, and is not seen.
- **Fixed:** insets refused on a turned output (transform) were only written in
  the log. The error overlay is now shown too.
- **Changed:** `above_cursor` now works on `top` and `overlay` layers only (see
  below).

Measured **in a VM**: CPU time in ms per second, median of 3 runs of 15 s,
with the demo insets (scripts not in this repository), before → after.
*Hyprland*: Hyprland in the VM. *QEMU*: the threads of QEMU on the host, outside
the virtual CPUs: with virgl, they run the OpenGL calls of the VM on the driver
of the host.

| Case | Hyprland | QEMU | Frames per second of the client |
|---|---|---|---|
| The cursor moving in circles (a fake absolute mouse, 125 Hz) | 41.2 → 40.0 | 90.6 → 88.5 | – |
| An `in_insets` bar redrawn at every frame, nothing else on screen | 38.1 → 34.9 | 111.8 → 108.0 | 59 → 59 |
| The same bar, with 4 still windows on the desktop | 46.0 → 34.8 | 122.3 → 108.8 | 63 → 63 |

- Before: `third-iteration-final`. After: this version, built before the
  fixes of both reviews.
- The same build moves by 2 to 3 ms/s from one series to the next in the
  Hyprland column: only the last case is clearly above the noise. The noise of
  the QEMU column was not measured.
- The method is weak: 3 runs per version, the two versions were not measured
  in turn, and the spread is not given.
- The work of the GPU could not be measured in this VM. From the code, not
  measured: before, a frame of the bar redrew the whole desktop
  (1230×750 px); now it redraws only the margins and their layers.

## What it adds

### `insets`: black margins per output

```lua
hl.monitor({ output = "DP-1", mode = "1920x1080", insets = { top = 20, right = 0, bottom = 30, left = 50 },
             insets_color = "#374151" })
```

- Each edge can be set on its own, 0 or more. A negative value counts as 0.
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
- Clients see the same smaller output: `wl_output` gives the desktop as its
  mode, with a physical size in millimetres reduced in proportion (so the DPI
  stays right), and `xdg_output` gives the same logical size. Screenshots show
  the desktop only, without the margins.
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
  margin. It never leaves it: a layer that asks for more gets the size of the
  margin in its configure event, so it is resized, not cut. A layer that its
  own margins push out of the margin keeps its size, and is not seen.
- It reserves nothing: the desktop is already smaller.
- It is drawn over the black of the margin, and its drawing stops at the edge
  of the margin.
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

- It works on `top` and `overlay` layers only. On `bottom` and `background`
  layers it is ignored: clicks go to the windows first, so such a layer would
  be drawn over windows that still get the clicks.
- With 1 or 2, the layer is drawn after everything else: the cursor, the drag
  icon, the popups of other layers and the closing fade of menus pass under it.
- Its own popups (its menus) are not: they are drawn with the other popups,
  under the cursor, so the cursor can be seen in them.
- With 1, a layer that should let clicks go through to the window below can
  set an empty input region, as usual in Wayland.
- With 2, a relative move stops at the first edge of the layer that it
  crosses, and the pointer slides along that edge. It never jumps over the
  layer, even when it moves fast, or diagonally near a corner. A position
  inside the layer coming from an absolute device or a warp goes to the nearest
  edge of the layer that is on an output.
- Only shown layers count: a layer hidden by a fullscreen window (a `top`
  layer) or faded out is not an invisible wall.
- With 2, the layer is a wall on purpose: a layer as wide as the output, in the
  middle of it, would cut the output in two for the pointer.
- The cursor is painted only when its image touches such a layer (or a
  margin); everywhere else, the hardware cursor is kept.
- It has no effect while the session is locked, and on `in_insets` layers.
- To stay over fullscreen windows too, the layer should be on the `overlay`
  layer: `top` layers are hidden by fullscreen windows, as before.

## Videos and screenshots

Recorded in the test VM, on output `Virtual-1`: mode 1280×800, insets top 20,
bottom 30 and left 50, so the desktop is 1230×750. They show the whole window
of the VM on the host. The videos have no sound; the tests are those of
`tools/settings-test/`.

1. **The margins.** The cursor stops at the edges of the desktop and never
   enters a margin. There is no margin on the right, so the cursor goes to the
   edge of the screen there.

   https://github.com/user-attachments/assets/5f97ea59-662d-4cba-a4c2-db249d9e51d2

2. **Fullscreen.** A fullscreen window fills the desktop only; the margins and
   the bar stay.

   https://github.com/user-attachments/assets/100a40eb-bb86-47c7-b94f-64399d1717a4

3. **Insets, live.** Insets and their colour changed with `hyprctl eval`.
   Insets that leave no room for the desktop are refused (red banner). "Reset"
   reloads the config.

   https://github.com/user-attachments/assets/e8d5a8e3-3a1b-4e48-a7ef-50b21befb88d

4. **Bars in a margin, placed freely.** A bar asks for 60 px and fills the
   30 px margin. Bars stop at the sides of the desktop. A bar on an edge
   without a margin is a normal layer. Two small bars are placed freely in the
   top margin.

   https://github.com/user-attachments/assets/ac18e7e2-dbbb-4ca3-b7c1-eef9a2f9cc56

5. **Menus next to the bar.** The red menu may not be moved, so it is cut at
   the edge of the desktop. The green one is moved by Hyprland so that it fits.

   https://github.com/user-attachments/assets/5e044cc3-c2ed-496e-b2d6-6475a3b749cb

6. **`above_cursor` 0, 1 and 2.** Grey: the cursor is over the layer. Orange:
   the cursor goes under it, and clicks are still counted. Blue: the cursor
   cannot enter it, even with fast moves. Then the menu of a layer with the
   value 1: the cursor is seen over the menu.

   https://github.com/user-attachments/assets/2fd471a8-ae65-4564-be56-300480471e59

7. **Drag and drop.** The drag icon goes under the orange and blue layers, and
   is cut at the margin.

   https://github.com/user-attachments/assets/c5b6fac6-b438-46f1-bfb6-82b1b2c0a847

8. **Lock screen, then quit.** The bars in the margins stay over the lock
   screen (`above_lock = 1`); the test layers are hidden. Then "Quit" closes
   every test.

   https://github.com/user-attachments/assets/7d996756-6ce9-4720-ae1c-7a6c6d14d020

![The red menu opens above, exactly where asked, and is cut at the top edge of the desktop; the bar stays whole and stops at the side of the desktop](media/discussion/red-menu-cut-under-bar.png)

The menu test window (`tools/settings-test/MenuTest.qml`) opens two kinds of menus (xdg popups):

- **green, the normal case**: the app lets the compositor move its menu (flip,
  slide) when it does not fit;
- **red, a rare case**: the app forbids any move. xdg-shell allows it; it is
  even the default ("The default adjustment is none", `set_constraint_adjustment`).
  Real toolkits allow moves: GTK popovers, for example, ask for flip and slide.

![A terminal in fullscreen: it fills the desktop, and the margins and the bar stay](media/discussion/fullscreen-bar-in-margin.png)

## How the patch works (short)

- `CMonitor::m_pixelSize`, the size the desktop is drawn at, is reduced by the
  insets. The swapchain size still comes from the mode (`Monitor.cpp`).
- In `CHyprOpenGLImpl::end()`, the final copy to the output buffer is moved by
  the left and top insets. Then `renderInsets()` clears the margins to
  `insets_color` and draws the `in_insets` layers where they were placed, cut
  at their margin (while the session is locked, only those with `above_lock`).
  The frame damage sent to the output is moved the same way, and the margins
  are added to it (`OpenGL.cpp`, `Renderer.cpp`).
- A commit of an `in_insets` layer only schedules a frame of its output, and
  damages nothing (`LayerSurface.cpp`).
- `in_insets` layers are skipped by the normal pass and by the hit tests. In
  `arrangeLayerArray()`, the normal placement code places them with their
  margin as bounds, then shrinks their box to it (a layer pushed out keeps its
  size), and they reserve nothing.
- `insets_color` is a field of the monitor rule. A change of colour only is a
  soft change of the rule. In `CMonitor::applyMonitorRule()`, insets on a
  turned output, or that leave a desktop of 0 px or less, are ignored, with the
  error overlay.
- The cursor: `getCursorPosForMonitor()` adds the insets. In `CPointerManager`,
  a cursor that would reach a margin switches to the painted cursor, and back
  to the plane when it leaves.
- `warpAbsolute()` maps absolute devices on the whole images, margins included,
  and `CMonitor::touchPos()` does the same for touch screens.
- `wl_output.geometry` sends the physical size of the desktop part of the
  screen, in proportion with the insets (`Output.cpp`).
- Outputs with insets block direct scanout.
- `above_cursor` layers are skipped by the normal pass and drawn once after the
  software cursor (`renderAboveCursorLayers()`, `Renderer.cpp`). Their popups
  stay in the normal popup pass. In
  `CPointerManager`, the check that switches to the painted cursor near a
  margin also looks at these layers. With the value 2, `move()` stops the
  motion at the first edge of their boxes that it crosses, and `warpTo()` and
  `warpAbsolute()` push a position out of them. `CLayerSurface::aboveCursor()`
  gives 0 for layers under `top`.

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
- `tools/settings-test/`: all the tests in one Quickshell window
  (`quickshell -p tools/settings-test/shell.qml`). Each test is shown or hidden
  with its box; closing the window closes them all. The demo config makes it
  float at the top of the desktop.
  - The insets of `Virtual-1`, live: one box per edge, presets, and a preset
    that Hyprland must refuse. Their colour. It shows the command sent, the
    answer of Hyprland and the size of the desktop. "Reset" reloads the config.
  - Test bars (`poc-bar`) on the bottom, left and right edges, and two small
    ones placed freely in the top margin.
  - `CursorLayers.qml`: three overlay layers in the middle of the first output,
    one per value of `above_cursor` (grey 0, orange 1, blue 2). Each counts the
    clicks it gets. Their rules are in the demo config.
  - `LayerMenu.qml`: an orange layer (value 1) that keeps a green menu open.
  - `MenuTest.qml`: a window with two buttons that open a popup. The green one
    opens above its button, and the compositor may move it. The red one opens
    on the side chosen with the arrows, and the compositor may not move it.
  - "Lock 20 s": a small test lock screen (Quickshell `WlSessionLock`), which
    unlocks by itself after 20 s.

## What was tested

All tests were run in an Arch Linux VM (QEMU/KVM, virtio-gpu with 3D, SPICE).
**Nothing was tested on real hardware.** In the last column, *human* means the
repository owner watched the test; *script* means Claude ran and checked it
with scripts in the VM (`hyprctl`, debugfs, fake input devices), and no human
watched it.

### Fourth iteration

One output, 1280×800, insets top 20, bottom 30 and left 50. The older tests
below were not run again, except the ones in this table.

| Test | Result | Checked by |
|---|---|---|
| Margins and the demo bar in the top margin | Unchanged | human |
| An animated `in_insets` bar in the bottom margin (a small Quickshell test client, not in this repository): a square that slides, the bar shown 10 s, then hidden 5 s, again and again | The client draws 60 frames per second. The square moves at a steady speed, with no stop and no jump. The bar appears and disappears cleanly | script (frame count), then human |
| Colour of the margins changed, then set back, from the settings app | The whole frame takes the colour | human |
| Session locked 20 s by the test client | The demo bar stays in its margin | human |
| A fake absolute mouse (uinput) aimed at 4 points inside an `above_cursor = 2` layer, near each of its sides | Before the fix: the pointer is inside the layer. After: at the nearest edge of the layer, within 1 px | script |
| Warps to the same 4 points | At the nearest edge of the layer | script |
| The fake absolute mouse aimed into each of the 4 margins | At the nearest edge of the desktop | script |
| What clients see (`wayland-info`), a screenshot (`grim`), the place of the demo bar (`hyprctl layers`) | As before: 1230×750 and 308×188 mm, a screenshot of 1230×750, the bar at 0,−20 and 1230×20 | script |
| The mouse over the three `above_cursor` test layers, and a drag icon moved towards a margin | As before | human |
| After the review fixes: the test layers unchecked in the settings app | The orange and blue layers (`above_cursor` 1 and 2) fade out like the grey one | human |
| After the review fixes: warps into two overlapping `above_cursor = 2` layers, 4 points | Always outside of both layers, at the nearest free edge | script |
| After the review fixes: `transform = 1` given with `hl.monitor` to the output with the demo insets, then `transform = 0` | Insets refused while it is turned (1280×800), back to 1230×750 after | script |
| After the review fixes: the absolute pointer, warps, the screenshot and the demo bar again | As above | script |
| After the second review: a fake relative mouse (uinput), a move into an `above_cursor = 2` layer from its left, then a large diagonal move that starts near its top left corner, outside it | Stopped at the edge of the layer (299, 350). The diagonal move slides along its top edge (y = 299) | script |
| After the second review: an `above_cursor = 2` rule on a `bottom` layer, and a warp inside it | Ignored: the pointer stays where it was sent (400, 350) | script |
| After the second review: an `in_insets` bar that its own margins push out of its margin | It is configured, and keeps its size (1230×20) | script |
| After the second review: a fake touch screen (uinput), touches at the centre of the screen, in the left margin, and near the bottom right corner in the bottom margin | At the centre of the desktop (590, 380), at its left edge (0, 380), at its bottom edge (1217, 749) | script |
| After the second review: `left = -50` given with `hl.monitor` | Counts as 0: the desktop is 1280×750 | script |
| After the second review: `transform = 1` given to the output with the demo insets, then a reload | Insets refused, with the error overlay (its red in a screenshot). After the reload: 1230×750, no overlay | script |
| After the second review: earlier script tests again: the absolute mouse and warps on an `above_cursor = 2` layer, warps into two overlapping layers, the transform | Unchanged | script |

### Colour, free placement in a margin, insets too large, physical size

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
| What clients see, read with `wayland-info` (the output is 320×200 mm): the demo insets, then none, then only right 100 | Demo: mode and logical size 1230×750, 308×188 mm. None: 1280×800, 320×200 mm. Right 100: 1180×800, 295×200 mm | script |
| Screenshot taken inside the session (`grim`), with the demo bar in its top margin | 1230×750, the desktop only: no margins, no `in_insets` bar | script |

### Third iteration (`above_cursor`)

One output, 1280×800, insets top 20, bottom 30 and left 50. Test layers from
`tools/settings-test/CursorLayers.qml`.

| Test | Result | Checked by |
|---|---|---|
| `above_cursor` 0, 1 and 2, with the mouse | 0: the cursor is over the layer, clicks counted. 1: the cursor is hidden under it, cut at its edge, clicks counted. 2: the cursor cannot enter from any side, slides along the edges, and fast moves do not cross | human |
| Warps into the layers (`hl.dsp.cursor.move`), 6 positions | Pushed to the nearest edge of layer 2 (left, right or top); unchanged in layers 0 and 1 | script |
| A `top` layer with `above_cursor = 2`, hidden by a fullscreen window | No invisible wall while hidden; the overlay layer 2 still blocks; it blocks again when the fullscreen ends | script |
| Drag icon (GTK 4 test app) | Passes under layers 1 and 2; with 2, only the icon goes under, the pointer stays out | human |
| Window menus opened under the layers | Drawn under the three layers. The closing fade of a menu goes over layer 0, as in unpatched Hyprland, and under layers 1 and 2 | human |
| Menu opened by a layer with the value 1 (`LayerMenu.qml`) | The cursor is seen over the menu, and is still hidden under the layer | script |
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

- Turned outputs (transform): insets are ignored, with the error overlay.
- Only the main surface of an `in_insets` layer is drawn: no subsurfaces, no
  popups, no animations or effects. Its whole buffer is drawn: the source box
  of `wp_viewporter` and the buffer transform are ignored (read in the code).
- The margins are repainted and sent as damage on every frame. It is simple,
  but does a bit of extra work.
- A screen shader set by the user is not applied to the margins and to
  `in_insets` layers: they are drawn after it.
- A tiny margin with a scale above 1 can round to a layer size of 0.
- A tablet mapped to one output, with a margin on the side of a neighbouring
  output, may move the cursor onto that output. Absolute devices need the whole
  images side by side, while relative mice need the desktops to touch.
- Touch screens were tested with a fake touch screen only. Touch is not
  blocked by `above_cursor = 2`: a touch on such a layer reaches it (read in
  the code).
- Right after `hl.monitor` is applied again, the cursor stays painted until the
  next move. Probably because the patch only checks whether the cursor touches a
  margin when the cursor moves (read in the code, not checked).
- `hyprctl monitors` shows the reduced size as the resolution and does not
  show the insets.
- Direct scanout is blocked under the reason used for a transform
  (`DS_BLOCK_TRANSFORM`), so `directScanoutBlockedBy` in `hyprctl monitors` is
  misleading (read in the code).
- Tools that arrange outputs with `wlr-output-management` (such as wdisplays or
  kanshi) get the native mode, as this protocol describes the device. They may
  think the output is larger than its desktop (read in the code, not tested).
- An `in_insets` layer is placed outside of the output that clients see, while
  wlr-layer-shell describes anchors on the edges of the output. Clients cannot
  tell the difference, as they never get their position.
- Insets that leave a desktop of only a few pixels are accepted.
- `above_cursor = 2` blocks the box of the layer, not its input region, and not
  its popups.
- A popup that overlaps an `above_cursor` layer (its own or another one) is
  drawn under it, but still gets the clicks there: popups of layers are tested
  before the layers (read in the code).
- Hyprland's notifications and its error overlay are drawn under
  `above_cursor` layers (read in the code).
- When an `above_cursor` layer appears or moves under a cursor that does not
  move, the cursor stays on the plane, over the layer, until its next move
  (same check as for the margins, read in the code).
- Each pointer motion looks at all the layers of all outputs. Cheap with a few
  layers; not measured.
- With the value 2, a layer that covers its whole output cannot push the
  pointer out, and a layer on an output that is turned off (DPMS) still blocks
  (read in the code).
- `above_cursor` was tested with one output only, and not with pointer
  constraints (games that lock or confine the pointer). While a client locks
  the pointer inside an `above_cursor = 2` layer, `warpTo()` still pushes it
  out of the layer, away from where the client locked it (read in the code
  while making the plugins).
- Only scale 1 was tested. Insets are in output pixels.
- With a fractional scale, the size of the desktop (not of the mode) must
  divide by the scale; if it does not, Hyprland picks a scale close to it, as
  for any mode (read in the code).
- `scale = auto` computes the density from the pixels of the desktop and the
  millimetres of the whole screen, so it can pick a smaller scale (read in
  the code).
- An `above_cursor = 2` layer that appears under the pointer does not push
  it out: the pointer moves freely inside until it leaves (read in the code).
- On an HDR or wide colour output, the margins and the `in_insets` layers are
  probably drawn without the colour management of the output (read in the
  code, not tested).
- No unit or `hyprtester` tests, and no wiki page.
- Not tested: a client that stays connected while the insets change
  (`wayland-info` connects after the change), real hardware, multi-GPU, HDR,
  screen sharing, mirrored outputs, a real lock screen app such as hyprlock.
