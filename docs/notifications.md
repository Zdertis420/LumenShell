# Desktop notifications

Lumen receives desktop notifications through Quickshell. Popups show plain text and leave the keyboard with the active application. Click × to dismiss a popup.

Set overrides under `modules.notifications` in the Lumen configuration. `anchor` defaults to `top-right` and accepts the four corners and four edge centers. An empty `screen` lets the compositor choose an output. Set an output name to pin the stack. `offsetX` and `offsetY` move the stack within the usable area.

`maxVisible` defaults to three. `defaultTimeoutMs` defaults to 5000. Notices wait until a slot opens. A critical notice can take the oldest visible noncritical notice's slot. A displaced notice keeps its timer.

Set `timerStyle` to `text` for remaining seconds, `line` for a shrinking progress line, or `circle` for a circular countdown. The default is `none`. Persistent notices have no indicator. The countdown follows the notice's actual expiry, including live replacements and time spent waiting after displacement.

```json
{"modules":{"notifications":{"timerStyle":"line","timerThickness":3,"timerRole":"primary"}}}
```

`timerRole` and `timerTrackRole` select theme colors. `timerThickness`, `timerSize` (circle diameter), `timerRadius` (line corners) and `timerGap` control the indicator geometry. Text uses `timerTextSize`, `timerFontFamily`, `timerFontWeight` and `timerFontItalic`.

The manifest lists size, margin, padding, gap, radius, border, font and color role settings with their defaults. Lumen uses the current theme and shared style settings. `fontFamily` sets the common typeface. The `source`, `title`, `body` and `control` text roles each accept a `FontFamily`, `FontWeight` and `FontItalic` suffix (for example `titleFontWeight` or `bodyFontItalic`) and a `Size` suffix. Unavailable fonts and colors with insufficient contrast fall back and produce a warning naming the setting.

To dismiss with the keyboard, bind the focus command in niri, then press Escape when the popup has focus:

```kdl
Mod+Shift+N { spawn "lumen" "modules" "call" "notifications" "focus"; }
```

Only one notification service can receive notices on a session bus. Quickshell reports a conflict in its log and retries when the competing service releases the name.

Replacing a visible notification with changed properties restarts its timer. An identical replacement can keep the original deadline due to Quickshell's native notification API.
