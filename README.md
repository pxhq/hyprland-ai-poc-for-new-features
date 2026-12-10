# Hyprland POC: output insets and an `above_cursor` layer rule

> **Honesty notice.** The code, the config and this README were written by
> Claude (Anthropic's Claude Opus 5.5), an AI. The ideas, the use cases and
> all visual testing come from a human (the repository owner), who watched each
> test in a VM and reported what he saw. This is a throwaway proof of concept,
> made to show what is being asked for. It is not a pull request and will not
> be maintained.

Patch against **Hyprland v0.57.2**: 15 files, about +115 lines.

## What is asked

Two features that a desktop shell cannot get today from config alone:

- **Black margins per output** (`insets`), drawn by the compositor. Uses: a
  look (on an OLED screen, black margins look like part of the bezel), or an
  external screen that cuts off its edges. Black by default; a setting for the
  colour would be welcome.
- **A layer drawn above the cursor and the drag icon** (`above_cursor`), so
  that they pass under a look-only bar and are cut at its edge, as at the edge
  of the screen. Use: an indicator bar that looks like part of the hardware on
  an OLED laptop.

This repository only shows that both can be done. The question for the Hyprland
team: would you accept them, and how would you rather design them?

## What it adds

### `insets`: black margins per output

```lua
hl.monitor({ output = "DP-1", mode = "1920x1080", insets = { top = 0, right = 0, bottom = 30, left = 50 } })
```

- Each edge can be set on its own, 0 or more.
- The output keeps its native mode. Hyprland draws the whole desktop in the
  smaller rectangle that is left, without scaling, then paints the margins
  black before the frame goes to the screen.
- This is different from the driver's underscan, which scales down the whole
  image. Here the compositor does the work, so it does not depend on the driver.
- For Hyprland, the output is just smaller, so windows, fullscreen, popups, the
  cursor and drag-and-drop all stop at the edge, with no code for each of them.
  The cost: in this POC, such an output uses the software cursor and no direct
  scanout (see the limits).

### `above_cursor`: a layer drawn over everything

```lua
hl.layer_rule({ match = { namespace = "^my-bar$" }, above_cursor = true })
```

- The layer is drawn after the cursor and the drag icon, so they pass under it
  and are cut at its edge.
- Meant for look-only layers, like an indicator bar. On a clickable layer, the
  cursor would be hidden.
- It is off by default. In the code, it is not drawn while the session is
  locked; this was not tested.

## Screenshots

All taken in the test VM, on output `Virtual-1`: mode 1280×800, insets
bottom 30 and left 50, so the desktop is 1230×770. The yellow notes were added
afterwards. These images were captured from the host, around the VM window: a
screenshot taken inside the session (with `grim`) only shows the 1230×770
desktop, without the margins.

![Black margins on the left and at the bottom; a menu that may not be moved is cut at their edge](media/insets.png)

*The black margins are drawn by Hyprland. A menu that may not be moved is cut
at their edge. The terminal shows the setting and what `hyprctl` reports.*

![A menu that may be moved stays out of the bar and out of the margins](media/insets-movable-menu.png)

*In the normal case, Hyprland moves the menu so that it stays out of the bar
and out of the margins.*

The test app (`tools/menu-test/`) opens two kinds of menus (xdg popups):

- **green, the normal case**: the app lets the compositor move its menu (flip,
  slide) when it does not fit;
- **red, a rare case**: the app forbids any move. xdg-shell allows it; it is
  even the default ("The default adjustment is none", `set_constraint_adjustment`).
  Real toolkits allow moves: GTK popovers, for example, ask for flip and slide.

![Green menu opened below the bar; red menu hidden under the bar](media/menus-near-bar.png)

### The popup bug, on video

![Video: a closing menu is drawn over the bar](media/popup-close-over-bar.gif)

*Also as MP4: [media/popup-close-over-bar.mp4](media/popup-close-over-bar.mp4).
Recorded in the VM with `wf-recorder`, on the patched build, but with the
`above_cursor` rule turned off, so the bar is a plain top layer as in stock
Hyprland, and with the fade-out of popups turned on. See
[A bug found on the way](#a-bug-found-on-the-way-stock-v0572).*

## How the patch works (short)

- `CMonitor::m_pixelSize`, the size the desktop is drawn at, is reduced by the
  insets. The swapchain size still comes from the mode (`Monitor.cpp`).
- In `CHyprOpenGLImpl::end()`, the final copy to the output buffer is moved by
  the left and top insets, and the margins are cleared to black. The frame
  damage sent to the output is moved the same way (`Renderer.cpp`).
- Outputs with insets block direct scanout and use the software cursor.
- `above_cursor` is a new layer rule effect. These layers are skipped in the
  normal pass and drawn by `renderAboveCursorLayers()`, after
  `renderSoftwareCursorsFor()`, popups included.
  An output with such a layer uses the software cursor.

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
bar). The output names `Virtual-1` and `Virtual-2` and the start of
`spice-vdagent` are specific to the test VM. The main key is ALT, because the
host desktop keeps SUPER.

- `config-v1-overlays/`: an earlier attempt with an unpatched Hyprland and
  config only (black Quickshell bands). It shows the limits: windows are still
  drawn under the bands, and the cursor goes into them.
- `tools/menu-test/`: a small Quickshell window with two buttons that open a
  popup. The green one opens above its button, and the compositor may move it.
  The red one opens on the side chosen with the arrows, and the compositor may
  not move it.

## What was tested

All tests were seen by a human in an Arch Linux VM (QEMU/KVM, virtio-gpu with
3D, SPICE), with two outputs: 1280×800 and 640×480. **Nothing was tested on
real hardware.**

| Test | Result |
|---|---|
| Odd insets (bottom 30, left 50, others 0) | Only those two edges are black, at the right size |
| Two outputs with different insets | Each output has its own |
| Mode | Stays native (1280×800); the desktop is 1230×770, with no scaling and sharp text |
| Maximized window, fullscreen asked by the app | Fills the rectangle left, under the bar |
| Floating window, cursor, drag-and-drop | Cut at the edge; the cursor cannot enter the margins |
| No garbage on screen when moving the cursor or windows | Pass |
| YouTube fullscreen in Firefox | Bar and margins stay visible |
| `above_cursor` bar: cursor and drag icon | Pass under the bar, cut at its edge |

Fullscreen under the bar uses no patch, only a Lua hook in the config:
`window.fullscreen` → `fullscreen_state({ internal = 1, client = 2 })`.

## Known limits of this POC

- Rotated outputs (transform): insets are ignored, with an error in the log.
- `hyprctl monitors` shows the reduced size as the resolution and does not
  show the insets.
- The margins are repainted and sent as damage on every frame. It is simple,
  but does a bit of extra work.
- The margin colour is hard-coded to black. Black by default, with a setting
  for the colour, would be better.
- Screenshots and recordings made inside the session (`grim`, `wf-recorder`)
  show the desktop only (1230×770), without the margins. The bar is in them,
  with or without `above_cursor`.
- Insets are not checked against the mode: insets as large as the output give
  a negative desktop size.
- Only scale 1 was tested. Insets are in output pixels.
- Outputs with insets use the software cursor and no direct scanout. For the
  cursor, this is a shortcut: the hardware cursor could be kept and moved by
  the insets. `above_cursor` does need the software cursor, because the
  hardware cursor is drawn on top of everything.
- No unit or `hyprtester` tests, and no wiki page.
- Not tested: real hardware, multi-GPU, HDR, screen sharing, the lock screen.

## Another design worth considering

The main cost of this POC is the software cursor. It could be avoided:

- For insets, the hardware cursor can stay. It only has to be moved by the
  insets (its position comes from `getCursorPosForMonitor()`), and its image cut
  where it would cover a margin.
- For the bar, the cursor does not have to go under it: it can stop at the
  bar's edge, as at the edge of the screen. The bar is then a top margin in
  which one layer is allowed to draw. Windows, popups, the cursor and drag
  icons already stop at the edge of a margin, so `above_cursor` and the
  software cursor are no longer needed.

None of this is in the POC.

## A bug found on the way (stock v0.57.2)

When a popup closes, its fade-out snapshot is drawn after every layer
(`src/render/Renderer.cpp`, around line 1352). A popup that was under a top
layer is shown over it while it fades out: about 0.2 s in the video above (12
to 14 frames at 60 fps, the first ones fully opaque). It was first seen on an
unpatched v0.57.2, before the patch was written. On `main`, the code was read
on 2026-12-10, not run: it is the same (line 1366).

To see it:

1. Use Hyprland with its default animations. With this repository's config,
   comment out the `fadePopupsOut` line and the `above_cursor` rule in
   `config/hypr/hyprland.lua`.
2. Put a top layer at the top of the screen, like the bar in
   `config/quickshell/`.
3. Run `tools/menu-test/`, move its window right under the bar, keep the ↑
   arrow, and click the red button: its menu opens above, hidden under the bar.
4. Click the red button again: while the menu fades out, it shows over the bar.

Workaround in the config: `hl.animation({ leaf = "fadePopupsOut", enabled = false })`.

With the patch, an `above_cursor` layer is drawn after these snapshots, so the
bug does not show on such a layer. It is hidden there, not fixed.
