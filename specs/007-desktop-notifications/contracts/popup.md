# Contract: Popup and Settings

All settings use `modules.notifications` and the existing module configuration resolver.

| Setting | Default | Behavior |
|---|---|---|
| `anchor` | `top-right` | `top-left`, `top-center`, `top-right`, `left-center`, `right-center`, `bottom-left`, `bottom-center`, or `bottom-right`. |
| `screen` | Empty | Resolve the focused output when a stack opens. A nonempty output name overrides it. |
| `offsetX`, `offsetY` | 0 | Signed logical pixel offsets. Fall back per axis when an offset would move the stack out of bounds. |
| `maxVisible` | 3 | Integer from 1 to 10, further limited by available space. |
| `defaultTimeoutMs` | 5000 | Integer from 1 to 600000. Applies to new notices and replacements that use the ordinary default. |
| `timerStyle` | `none` | `none`, `text`, `line` or `circle`. Shows remaining time only for timed notices. Switching styles live preserves the current deadline. |
| Timer visual overrides | Theme and Style tokens | `timerRole`, `timerTrackRole`, `timerThickness`, `timerSize`, `timerRadius`, `timerGap`, `timerTextSize`, `timerFontFamily`, `timerFontWeight` and `timerFontItalic`. |
| Visual overrides | Theme and Style tokens | Surface, text, border, urgency and control roles, per-role font properties, width, margins, padding, gap, corner radii, and border widths. |

The stack reserves no compositor space and accepts pointer input over rendered popups only. Measure against the usable area and fit an ordered prefix. Wrap and elide text as necessary so even on a small display a popup can keep its dismiss control visible. New notices grow inward from the top or bottom. Side-center stacks remain vertically centered. Moving or reflowing a popup keeps its existing deadline.

Report the fitted stack and whether it has reached its count or geometry limit. When a critical notice takes a slot, fit it in that slot, shortening its displayed text as needed to keep it visible within the available area.

Resolve a named output from the shell screen list. With no available named output, let the compositor place the layer surface. Restore the configured output when it returns. Report unavailable configured values by key.

`lumen modules call notifications focus` grants keyboard focus to the newest visible notice when one exists. Escape dismisses that notice. Release keyboard focus and restore the previous window whenever the focused notice leaves the visible stack, including closure, critical displacement, geometry shrink, and surface teardown. Arrival and hover never acquire keyboard focus. Publish the binding example and state that the user supplies the binding.

[niri IPC requests](https://niri-wm.github.io/niri/niri_ipc/enum.Request.html#variant.FocusedOutput)
