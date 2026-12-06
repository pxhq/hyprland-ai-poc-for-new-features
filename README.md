# Hyprland POC: output insets and an `above_cursor` layer rule

> **Honesty notice.** The code, the config and this README were written by
> Claude (Anthropic's Claude Opus 5.5), an AI. The ideas, the use cases and
> all visual testing come from a human (the repository owner), who watched each
> test in a VM and reported what he saw. This is a throwaway proof of concept,
> made to show what is being asked for. It is not a pull request and will not
> be maintained.

Patch against **Hyprland v0.57.2**: 15 files, about +107 lines.

## What it adds

### 1. `insets`: black margins per output

```lua
hl.monitor({ output = "DP-1", mode = "1920x1080", insets = { top = 0, right = 0, bottom = 30, left = 50 } })
```

- Each edge can be set on its own, from 0 up to any size.
- The output keeps its native mode. Hyprland draws the whole desktop in the
  smaller rectangle that is left, without scaling, then paints the margins
  black before the frame goes to the screen.
- This is different from the driver's underscan, which scales down the whole
  image. Here the compositor does the work, so it does not depend on the driver.
- For Hyprland, the output is just smaller. Windows, fullscreen, popups, the
  cursor and drag-and-drop all stop at the edge with no extra code.

Use cases: a status bar that looks like part of the hardware on an OLED
laptop; external screens that cut off their edges.

### 2. `above_cursor`: a layer drawn over everything

```lua
hl.layer_rule({ match = { namespace = "^my-bar$" }, above_cursor = true })
```

- The layer is drawn after the cursor and the drag icon, so they pass under it
  and are cut at its edge.
- Meant for look-only layers, like an indicator bar. On a clickable layer, the
  cursor would be hidden.
- It is off by default, and it is not drawn while the session is locked.

## How the patch works (short)

- `CMonitor::m_pixelSize`, the size the desktop is drawn at, is reduced by the
  insets. The swapchain size still comes from the mode (`Monitor.cpp`).
- In `CHyprOpenGLImpl::end()`, the final copy to the output buffer is moved by
  the left and top insets, and the margins are cleared to black. The frame
  damage sent to the output is moved the same way (`Renderer.cpp`).
- Outputs with insets block direct scanout and use the software cursor.
- `above_cursor` is a new layer rule effect. These layers are skipped in the
  normal pass and drawn after `renderSoftwareCursorsFor()`, popups included.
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
  popup above themselves. On the green one, the compositor may move the popup;
  on the red one, it may not.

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
- Not tested: real hardware, multi-GPU, HDR, screen sharing, screenshots, the
  lock screen.

## A bug found on the way (stock v0.57.2)

When a popup closes, its fade-out snapshot is drawn after every layer
(`src/render/Renderer.cpp`, around line 1352). For about 4 frames, a popup that
was under a top layer is shown over it. Workaround in the config:
`hl.animation({ leaf = "fadePopupsOut", enabled = false })`.
