# Hyprland POC: output insets, and a bar that lives in a margin

> **Honesty notice.** The code, the config and this README were written by
> Claude (Anthropic's Claude Opus 5.5), an AI. The ideas and the use cases come
> from a human (the repository owner). He watched most tests in a VM and
> reported what he saw; the others were run and checked by Claude with scripts,
> as marked in the table of tests. This is a throwaway proof of concept,
> made as a demonstration. It is not a pull request and will not
> be maintained.

Patch against **Hyprland v0.57.2**: 19 files, +214 / −20 lines.

This is the second iteration. The first one, quicker and dirtier, is on the
branch [`first-iteration`](https://github.com/pxhq/hyprland-ai-poc-for-new-features/tree/first-iteration): it drew the bar above
the cursor (`above_cursor`) and forced the software cursor. This one does not.

## What it adds

### `insets`: black margins per output

```lua
hl.monitor({ output = "DP-1", mode = "1920x1080", insets = { top = 20, right = 0, bottom = 30, left = 50 } })
```

- Each edge can be set on its own, 0 or more.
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

- The layer fills the margin of the edge it is anchored to, and gets the size
  of that margin. It reserves nothing: the desktop is already smaller.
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

## Screenshots

Taken in the test VM, on output `Virtual-1`: mode 1280×800, insets top 20,
bottom 30 and left 50, so the desktop is 1230×750. They were captured from the
host, around the VM window, at about 88 % of the real size. The notes under
each image were added afterwards.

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
  the left and top insets, and the margins are cleared to black. Then the
  `in_insets` layers are drawn in their margins, over the black (while the
  session is locked, only those with `above_lock`). The frame
  damage sent to the output is moved the same way (`OpenGL.cpp`, `Renderer.cpp`).
- `in_insets` layers are skipped by the normal pass, placed in their margin by
  `arrangeLayerArray()`, and skipped by the hit tests.
- The cursor: `getCursorPosForMonitor()` adds the insets. In `CPointerManager`,
  a cursor that would reach a margin switches to the painted cursor, and back
  to the plane when it leaves.
- `warpAbsolute()` maps absolute devices on the whole images, margins included.
- Outputs with insets block direct scanout.

## Try it

```sh
git clone --branch v0.57.2 --recurse-submodules https://github.com/hyprwm/Hyprland
cd Hyprland
git apply /path/to/hyprland-poc.patch
make release
./build/Hyprland
```

Demo config, in `config/`: Hyprland (Lua), Quickshell (a purple bar with a
clock, namespace `poc-bar`) and kitty (blue background, to tell it from the
bar). The output names `Virtual-1` and `Virtual-2` are specific to the test VM.
The main key is ALT, because the host desktop keeps SUPER.

- `config-v1-overlays/`: an earlier attempt with an unpatched Hyprland and
  config only (black Quickshell bands). It shows the limits: windows are still
  drawn under the bands, and the cursor goes into them.
- `tools/menu-test/`: a small Quickshell window with two buttons that open a
  popup. The green one opens above its button, and the compositor may move it.
  The red one opens on the side chosen with the arrows, and the compositor may
  not move it.

## What was tested

All tests were run in an Arch Linux VM (QEMU/KVM, virtio-gpu with 3D, SPICE),
with two outputs: 1280×800 and 640×480. **Nothing was tested on real
hardware.** In the last column, *human* means the repository owner watched the
test; *script* means Claude ran and checked it with scripts in the VM
(`hyprctl`, debugfs, fake input devices), and no human watched it.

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
| Session locked by a small test client (Quickshell `WlSessionLock`, not hyprlock) | A bar without `above_lock` is hidden; a bar with `above_lock = 1` stays in its margin | human |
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
- The margin colour is hard-coded to black.
- A screen shader set by the user is not applied to the margins and to
  `in_insets` layers: they are drawn after it.
- The top-left corner belongs to both the top and the left margin, so a top bar
  and a left bar overlap there (same for the other corners).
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
- Insets are not checked against the mode: insets as large as the output give
  a negative desktop size.
- Only scale 1 was tested. Insets are in output pixels.
- No unit or `hyprtester` tests, and no wiki page.
- Not tested: real hardware, multi-GPU, HDR, screen sharing, screenshots taken
  inside the session, mirrored outputs, a real lock screen app such as hyprlock.
