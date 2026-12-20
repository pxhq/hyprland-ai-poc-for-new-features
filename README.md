# Hyprland POC: output insets, a bar that lives in a margin, and layers above the cursor

> **Honesty notice.** The code, the config and this README were written by
> Claude (Anthropic's Claude Opus 5.5), an AI. The ideas and the use cases come
> from a human (the repository owner), who watched most tests in a VM and
> reported the results; the other tests were run and checked by Claude with
> scripts, as marked below. This is a throwaway proof of concept, made as a
> demonstration. It is not a pull request and will not be maintained.

There are two proofs of concept of these features:

- **this patch** against Hyprland v0.57.2 (23 files, +417 / −41 lines): it
  shows how they fit inside Hyprland;
- **two plugins**, hyprunderscan and hyprontop, in
  [pxhq/hyprland-insets-plugins](https://github.com/pxhq/hyprland-insets-plugins):
  they let the features be tried on a stock Hyprland 0.57.2, without building
  it. They were also written by Claude, tested in a VM only, and will not be
  maintained either.

Older versions of the patch are on their own branches:
[`third-iteration-final`](https://github.com/pxhq/hyprland-ai-poc-for-new-features/tree/third-iteration-final)
(the version first linked in the discussion),
[`third-iteration`](https://github.com/pxhq/hyprland-ai-poc-for-new-features/tree/third-iteration),
[`second-iteration`](https://github.com/pxhq/hyprland-ai-poc-for-new-features/tree/second-iteration)
and [`first-iteration`](https://github.com/pxhq/hyprland-ai-poc-for-new-features/tree/first-iteration).
This README was shortened:
[the longer version](https://github.com/pxhq/hyprland-ai-poc-for-new-features/blob/2cb0b37af8687a81db12586be650e602e284c557/README.md)
gives every test, the measures and all the known limits.

## What it adds

### `insets`: margins per output

```lua
hl.monitor({ output = "DP-1", mode = "1920x1080", insets = { top = 20, right = 0, bottom = 30, left = 50 },
             insets_color = "#374151" })
```

- The output keeps its native mode. Hyprland draws the desktop, without
  scaling, in the rectangle that the margins leave, then paints the margins
  (black by default, alpha ignored). Unlike the underscan of some drivers, the
  image is not scaled down, and it does not depend on the driver.
- For Hyprland, the output is just smaller: windows, fullscreen, popups, the
  cursor and drag-and-drop stop at its edge, with no code for each of them.
  Clients see the smaller output too (`wl_output`, with millimetres in
  proportion, and `xdg_output`), and screenshots show the desktop only.
- Absolute pointers and touch screens cover the whole image, margins
  included; a position in a margin goes to the nearest edge of the desktop.
- The hardware cursor is kept. Near an edge with a margin, the cursor is
  painted instead, so it is cut at that edge.
- Insets that leave no room for the desktop, or on a turned output, are
  refused, with the error overlay. A negative value counts as 0.

### `in_insets`: a layer drawn in a margin

```lua
hl.layer_rule({ match = { namespace = "^my-bar$" }, in_insets = true, above_lock = 1 })
```

- The layer is placed in the margin of the edge it is anchored to, as any
  layer is placed on an output, and never leaves it. The corners belong to no
  edge. It reserves nothing.
- The pointer never enters a margin, so the layer cannot be clicked: it is
  meant for look-only layers, like an indicator bar.
- On an edge without a margin, it is a normal layer. While the session is
  locked, it is drawn only with the existing `above_lock` rule.

### `above_cursor`: a layer on the desktop that nothing goes over

```lua
hl.layer_rule({ match = { namespace = "^my-widget$" }, above_cursor = 2 })
```

| Value | The cursor | Clicks |
|---|---|---|
| 0 (default) | Goes over the layer, as for any layer | Reach the layer |
| 1 | Passes under the layer, and is hidden there | Still reach the layer |
| 2 | Cannot enter the layer | The pointer never gets there |

- For `top` and `overlay` layers only.
- With 1 or 2, the layer is drawn after everything else: the cursor, the drag
  icon and the popups of other layers pass under it. Its own menus stay under
  the cursor.
- With 2, a move stops at the first edge of the layer that it crosses and
  slides along it, even when fast or diagonal; a warp or an absolute device
  goes to the nearest edge. Only shown layers count.
- The cursor is painted only when its image touches such a layer; everywhere
  else, the hardware cursor is kept.

## Videos

Recorded in the test VM: mode 1280×800, insets top 20, bottom 30 and left 50,
so the desktop is 1230×750. No sound.

1. **The margins.** The cursor stops at the edges of the desktop. There is no
   margin on the right, so the cursor goes to the edge of the screen there.

   https://github.com/user-attachments/assets/5f97ea59-662d-4cba-a4c2-db249d9e51d2

2. **Fullscreen.** A fullscreen window fills the desktop only; the margins and
   the bar stay.

   https://github.com/user-attachments/assets/100a40eb-bb86-47c7-b94f-64399d1717a4

3. **Insets, live.** Insets and their colour changed with `hyprctl eval`;
   insets that leave no room are refused (red banner).

   https://github.com/user-attachments/assets/e8d5a8e3-3a1b-4e48-a7ef-50b21befb88d

4. **Bars in a margin, placed freely.** A bar that asks for 60 px fills the
   30 px margin; a bar on an edge without a margin is a normal layer.

   https://github.com/user-attachments/assets/ac18e7e2-dbbb-4ca3-b7c1-eef9a2f9cc56

5. **Menus next to the bar.** The red menu forbids any move (xdg-shell allows
   it; real toolkits rarely do), so it is cut at the edge of the desktop. The
   green one is moved by Hyprland so that it fits.

   https://github.com/user-attachments/assets/5e044cc3-c2ed-496e-b2d6-6475a3b749cb

6. **`above_cursor` 0, 1 and 2.** Grey: the cursor is over the layer. Orange:
   it goes under it, and clicks are still counted. Blue: it cannot enter, even
   with fast moves.

   https://github.com/user-attachments/assets/2fd471a8-ae65-4564-be56-300480471e59

7. **Drag and drop.** The drag icon goes under the orange and blue layers, and
   is cut at the margin.

   https://github.com/user-attachments/assets/c5b6fac6-b438-46f1-bfb6-82b1b2c0a847

8. **Lock screen.** The bars in the margins stay over the lock screen
   (`above_lock = 1`); the test layers are hidden.

   https://github.com/user-attachments/assets/7d996756-6ce9-4720-ae1c-7a6c6d14d020

## How the patch works

- `CMonitor::m_pixelSize`, the size the desktop is drawn at, is reduced by the
  insets; the swapchain keeps the size of the mode (`Monitor.cpp`). Insets and
  `insets_color` are fields of the monitor rule.
- In `CHyprOpenGLImpl::end()`, the final copy is moved by the insets, then
  `renderInsets()` paints the margins and draws the `in_insets` layers. The
  frame damage is moved the same way (`OpenGL.cpp`, `Renderer.cpp`).
- `in_insets` layers are skipped by the normal pass and the hit tests, and
  `arrangeLayerArray()` places them with their margin as bounds. A commit of
  such a layer only schedules a frame (`LayerSurface.cpp`).
- `CPointerManager` adds the insets to the cursor position, and switches to
  the painted cursor near a margin or an `above_cursor` layer. With the value
  2, `move()` stops at the first edge crossed, and `warpTo()` and
  `warpAbsolute()` push a position out (`outsideBlockingLayers()`).
- `above_cursor` layers are drawn once, after the software cursor
  (`renderAboveCursorLayers()`, `Renderer.cpp`).
- `warpAbsolute()` and `CMonitor::touchPos()` map absolute devices and touch
  screens on the whole image; `wl_output.geometry` sends the millimetres of
  the desktop part (`Output.cpp`).

## Try it

```sh
git clone --branch v0.57.2 --recurse-submodules https://github.com/hyprwm/Hyprland
cd Hyprland
git apply /path/to/hyprland-poc.patch
make release
./build/Hyprland
```

- `config/`: the demo config (Hyprland in Lua, a Quickshell bar with a clock
  in the top margin, kitty). The output names `Virtual-1` and `Virtual-2` are
  those of the test VM; the main key is ALT.
- `tools/settings-test/`: all the tests in one Quickshell window
  (`quickshell -p tools/settings-test/shell.qml`): live insets and colour,
  test bars, `above_cursor` layers, menus, a test lock screen.
- `config-v1-overlays/`: an earlier attempt with config only, which shows why
  a patch is needed.

## What was tested

In an Arch Linux VM (QEMU/KVM, virtio-gpu with 3D): one output of 1280×800,
two outputs for the tests of the second iteration. **Nothing was tested on
real hardware.** *Human*: the repository owner watched the test. *Script*:
Claude ran and checked it with scripts in the VM (`hyprctl`, debugfs, fake
input devices), and no human watched it.

| What | Checked by |
|---|---|
| Margins: sizes, colours, live changes, refused insets, native mode with sharp text, the cursor stopping at the edges, fullscreen | human and script |
| What clients see (`wl_output`, `xdg_output`) and screenshots (`grim`) | script |
| Bars in margins: on each edge, sizes, free placement, pushed out of their margin, an animated bar at 60 frames per second, lock screen | human and script |
| Menus next to a bar in a margin: cut at the edge, the bar unchanged | human, then script (identical frames) |
| An absolute mouse, a tablet pen and a touch screen (fake devices), margins included | script |
| `above_cursor` 0, 1 and 2: the cursor, clicks, fast and diagonal moves, warps, a `bottom` layer, fullscreen, drag icon, menus, fade out | human and script |
| The cursor plane (\*): moved by the insets, painted near margins and `above_cursor` layers | script |

(\*) In this VM, virtio-gpu hides its cursor planes from aquamarine, which
does not set `DRM_CLIENT_CAP_CURSOR_PLANE_HOTSPOT`, so Hyprland always paints
the cursor. The cursor plane was tested with `AQ_NO_ATOMIC=1`.

The patch was also reviewed by other AI models (Mistral Large 4, GLM 5.3, and
one more). The findings that reading the code confirmed are fixed, or in the
known limits.

## Known limits

- Turned outputs: insets are refused.
- An `in_insets` layer: only its main surface is drawn (no subsurfaces, no
  menus, no animations), and it cannot be clicked.
- The margins are repainted on every frame, and outputs with insets block
  direct scanout.
- When an `above_cursor` layer appears or moves under a still cursor, the
  cursor stays on its plane, over the layer, until it moves.
- `above_cursor = 2` blocks the box of the layer (not its input region or its
  popups), and does not block touch. A layer that appears under the pointer
  does not push it out. While a client locks the pointer inside such a layer,
  `warpTo()` still pushes it out (read in the code while making the plugins).
- Hyprland's notifications and error overlay are drawn under `above_cursor`
  layers.
- `hyprctl monitors` does not show the insets, and tools that use
  `wlr-output-management` (wdisplays, kanshi) get the native mode.
- Only scale 1 was tested; `scale = auto` can pick a smaller scale (read in
  the code).
- Not tested: real hardware, multi-GPU, HDR, screen sharing, mirrored outputs,
  hyprlock, games that lock or confine the pointer, `above_cursor` with
  several outputs. No unit or `hyprtester` tests, and no wiki page.

The longer version of this README lists every known limit.
