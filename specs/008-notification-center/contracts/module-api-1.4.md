# Contract: Additive Module Interface 1.4

Interface 1.4 extends the existing public 1.3 contract. Old manifests continue to load and their settings, contributions, command behavior and popup APIs stay compatible. `notifications` declares API 1.4, `contribute:bar` permission, and the `notifications/bell` contribution to `bar/items`. The existing 128-setting limit remains. No new Go notification helper or library.

## Module-local shared state

`api.shared` — nullable module-owned QML object reference, initially null, writable by the owning module. Module entry and its own contributed items receive the same API object, so changes to the reference and its reactive properties are visible across them. No access to another module's shared object through the public module list or settings. The owner initializes it before the module is reported loaded; contributed items are destroyed before owner/API unload. Clear the reference on owner teardown. Never serialize shared state or return it in diagnostics, module lists, CLI responses or config.

The notifications facade exposes read-only `unreadCount`, `doNotDisturb`, `centerOpen`, `serviceState`, and `toggleFromBell(slot)`. The method verifies a currently shown valid slot, snapshots its screen, edge and anchor geometry, and follows relevant geometry changes while live. Clicking same-display bell closes the open center; clicking another display relocates it when automatic targeting is enabled. If a named screen is configured, a bell click toggles the center on the resolved target, including its fallback display while the named screen is missing. The facade is null or inert during unload. The history store and native references remain internal to Main.

## Bar slot additions

`slot.anchorRect` — read-only-to-contributor nullable `{x, y, width, height}` in logical pixels relative to the slot's own screen, updated from the shown holder and existing bar panel origin. Null when the item is hidden, staged, dropped or no longer has a display. Reuse the calculation used by `BarWindow.openPopup`; ensure binding observes holder geometry, screen dimensions, edge and style. `slot.backgroundColor` — effective resolved bar surface color for that item's style (solid, island or frame) including configured alpha. Existing `slot.edge`, `slot.screenName`, `slot.vertical`, `slot.font`, `slot.itemPadding` and `slot.itemRadius` retain semantics. Old items may ignore new fields.

Bell conforms to existing implicit-size/vertical-bar conventions and uses bar style facts unless its own `bell*` overrides are set. Default bar right-hand list appends `notifications/bell`; short form `notifications` is valid for this sole contribution. A disabled owner removes its contribution through normal registry lifecycle; the bar remains usable and reports the missing/disabled item through its usual resolver. Explicit user bar lists are never rewritten. With a loaded owner but competing native service, the bell displays unavailable status instead of presenting it as zero unread.

## Availability

Extend `api.modules.list` and `lumen modules show notifications` with `notificationServiceState` (`unknown`, `available`, `unavailable`) for the notifications record. Registry state still independently describes loaded/disabled/failed. Other module records may omit this field. Use the existing Quickshell log follower, filtered by current process ID and native notification info/warning category, to map exact registration start/success/failure lines. Unknown is explicit until evidence exists; follower failure sets unknown. On restart take a bounded, category-only status snapshot and apply only if no newer live evidence superseded it. Normal received-event evidence may establish availability while loaded; later native failure/observation loss supersedes old evidence. Keep only the enum and safe reason; no notification content, full native log lines or history objects in registry diagnostics. A competing owner is left alone and native service retries automatically.

`api.modules.focusedOutput(callback)` queries the focused output name asynchronously through the versioned Go modules helper. The callback receives the output name or an empty string when unavailable. The helper uses niri's local IPC and returns only the name; pending requests are cancelled when the owning module unloads.

## Commands and bindings

`lumen modules call notifications focus` keeps its existing behavior for the visible popup stack. With the center open no popup is focusable. `lumen modules call notifications toggle-center` opens on the configured or default display when closed, closes when open, and returns a stable text result `opened`, `closed` or `unavailable` (no display or no usable module). The module is independently accessible with the bar disabled. Keep controller protocol and existing command selection unchanged. No automatic global binding.

```kdl
Mod+Shift+N { spawn "lumen" "modules" "call" "notifications" "toggle-center"; }
```

Document the additive contract in `docs/module-api.md` and `docs/bar.md`, and update the static API-documentation checks to include this 1.4 contract while preserving previous checks. Update current-default tests to scan 1.4 and expect the new bell, and retain separate checks for loading older manifests and rejecting new manifests on older runtimes. Update smoke expectations for advertised interface version. Extend existing `lumen modules show` output and its controller tests to display the safe notification service status when present, preserving output for older records that omit it.
