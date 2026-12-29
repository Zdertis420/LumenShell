# Feature Specification: Feature VIII — Notification Center

**Feature Branch**: Current branch (`main`)

**Created**: 2026-12-29

**Status**: Complete

**Input**: Extend desktop notifications with notification history, an unread count, a bar bell, individual removal and clear-all, do-not-disturb, configurable panel appearance and placement, and optional keyboard access.

## Clarifications

### Session 2026-12-29

- Q: When the notification history reaches its limit, what should happen to older notifications that are still active? → A: Keep all accepted active notifications accessible and apply the configured limit only to closed history.
- Q: While the notification center is open, should newly arriving notifications also appear as desktop popups? → A: No. Show all newly arriving notifications, including critical notifications, directly in the open center without creating popups.
- Q: What should happen to popups that are already visible or waiting when the notification center opens? → A: Hide both visible and waiting popups of every urgency, keep the notices accessible in the center, preserve started deadlines, and start the normal expiry interval for notices that were still waiting. Closing the center does not replay them.
- Q: Should the notification center keep its session history and do-not-disturb policy inside Quickshell, or use a Go backend for that state? → A: Extend the existing Quickshell-only notification module under an explicit feature-specific exception to Constitution Principle I.
- Q: How should the notification center behave when the user clicks outside its panel? → A: Make outside-click closing configurable and enabled by default, consuming the click when it closes the center.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Review missed notifications (Priority: P1)

As a desktop user, I want to revisit notices after popups disappear so that I can catch up at a convenient time.

**Why this priority**: Reviewing missed information is the primary purpose of the center.

**Independent Test**: Send timed and persistent notices, wait for the timed popups to expire, then open the center.

1. **Given** several notices have arrived, including notices waiting for popup space, **When** I open the center, **Then** I can scroll through their source, summary, body, received time and urgency in newest-first arrival order.
2. **Given** a retained notice, **When** its sender replaces its content, **Then** the same entry updates in place and retains its arrival position.
3. **Given** a popup expires or I dismiss it, **When** I reopen the center, **Then** its history entry remains. If the sender withdraws a still-active notice, its entry disappears.
4. **Given** unread notices, **When** I open the center, **Then** all retained notices are marked read and the unread count drops to zero. New notices of every urgency received while the center is open appear directly in its history and are marked read without showing a popup.
5. **Given** closed history reaches its configured limit, **When** another notice closes, **Then** only the newest closed entries up to the limit are retained by original arrival order. All accepted active notices remain accessible and the unread count reflects the retained entries.
6. **Given** notices are already visible or waiting for popup space, **When** I open the center, **Then** both groups remain accessible in the center without popups, and started expiry deadlines remain intact. Closing the center does not replay them.

### User Story 2 - Find and clear notifications (Priority: P1)

As a desktop user, I want a notification bell and clear controls so that I can see what needs attention and manage my history.

**Why this priority**: The center needs an obvious entry point and straightforward removal actions.

**Independent Test**: Send three notices, open the center through the bell, remove one, then clear the rest.

1. **Given** the bell is included in the bar, **When** notifications arrive while the center is closed, **Then** it shows their unread count and clicking it opens the center. Clicking the bell for the open center closes it.
2. **Given** an active and an expired entry, **When** I clear either entry, **Then** only that entry is removed. Clearing the active entry also dismisses the corresponding popup or queued notice and reports one user dismissal to its sender.
3. **Given** several retained entries, **When** I choose clear-all, **Then** all retained entries are removed, active notices represented by them are dismissed once, the unread count is zero, and an empty state appears.
4. **Given** the bar is disabled or the bell is absent, **When** I invoke my user-configured notification-center command, **Then** I can still open and close the center.

### User Story 3 - Work without interruptions (Priority: P1)

As a desktop user, I want do-not-disturb so that ordinary notifications accumulate silently while I work.

**Why this priority**: History makes interruption control practical without losing notices.

**Independent Test**: Enable do-not-disturb, send ordinary and critical notices, review the history, then disable do-not-disturb.

1. **Given** do-not-disturb is enabled, **When** ordinary or low-urgency notices arrive, **Then** their popups are suppressed and history and unread count still update.
2. **Given** the center is closed and the default critical-notice bypass is enabled, **When** a critical notice arrives during do-not-disturb, **Then** normal popup behavior applies. Changing the bypass preference allows critical notices to be silenced too.
3. **Given** ordinary notices are visible or waiting, **When** I enable do-not-disturb, **Then** affected popups disappear and waiting notices stop waiting for presentation. They remain in history and started expiry deadlines remain intact.
4. **Given** do-not-disturb suppressed several notices, **When** I disable it, **Then** future eligible notifications appear normally and previously suppressed notices remain available in the center without replaying their popups.
5. **Given** do-not-disturb is enabled, **When** I restart Lumen, **Then** my saved interruption preference is restored and history starts empty.

### User Story 4 - Place and personalize the center (Priority: P2)

As a desktop user, I want the center to fit my displays, bar and chosen theme so that it feels integrated with the shell.

**Why this priority**: Placement, accessibility and consistency make the feature useful across desktop layouts.

**Independent Test**: Open the center from different bar edges and displays, change its appearance and placement live, and close it using Escape.

1. **Given** the bell is on any of the four bar edges, **When** I click it using automatic placement, **Then** the center opens inward from that bell on its display, inside the usable screen area.
2. **Given** an open center, **When** I change its anchor, offset, display or appearance, **Then** it moves or restyles within one second, preserving history and scroll position where possible.
3. **Given** a named target display becomes unavailable, **When** the center is open, **Then** it moves to an available display, reports the unavailable setting and returns to the named display when it reconnects.
4. **Given** I deliberately opened the center with the bell or a configured command, **When** I press Escape or use the close control, **Then** it closes and keyboard focus returns to the previous window.
5. **Given** two independent appearance overrides, **When** one becomes invalid, **Then** only that value falls back and its setting is named in diagnostics.
6. **Given** the default outside-click behavior, **When** I click outside the panel on its display, **Then** the center closes and consumes that click. With outside-click closing disabled, the center stays open and outside clicks pass through.

### Edge Cases

- Empty history shows an empty state and disables clear-all. Missing source names display “Unknown application”. Empty bodies are valid, and long or formatted text is presented as plain text with wrapping or expansion within the panel.
- An observable sender replacement retains one logical history entry. An unknown replacement identifier follows existing new-notification behavior. A changed replacement of a retained read entry becomes unread when the center is closed. Identical replacements retain the existing service behavior.
- Clearing an expired entry never sends a second closure outcome. Clearing and sender closure that coincide result in one removal and one applicable native outcome.
- History eviction removes only the oldest closed records by original arrival order and adjusts unread count. Every accepted active notice, including persistent suppressed notices, remains accessible in the center until it closes. Closing an older active notice may immediately evict its history record if it falls outside the closed-history limit.
- For a timed notice suppressed before its first display, including a new notice received while the center is open, the normal sender/default expiry interval starts at suppression. A persistent suppressed notice remains active until the user clears it or the sender withdraws it. Suppression never claims user dismissal on the user's behalf.
- One center can be open at a time. Bell instances on different bars share history, unread count and interruption state. Outside-click closing applies on the panel's display. Clicking a bell on another display relocates the center there when automatic display selection is enabled.
- If no display is available, history and do-not-disturb continue operating. If every screen disappears while the center is open, close it cleanly and release focus. A competing notification service or unavailable notification module is reported without disabling other bar items.
- Reducing the history limit evicts oldest closed entries immediately and preserves all active entries. The existing active-notification capacity continues to apply. Restarting or unloading the notification feature clears session history and releases its panel surfaces.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Lumen MUST maintain one shared, newest-first session history for accepted desktop notifications, including active, expired, popup-dismissed, queued and suppressed notices. Each entry MUST show source, summary, body, received time and urgency. Sender withdrawal of an active notice MUST remove its history entry.
- **FR-002**: Observable sender replacements MUST update the corresponding retained entry in place, preserving arrival position and received time. History MUST contain at most one retained entry per logical notification.
- **FR-003**: Closed history MUST default to retaining 100 entries and support a configurable limit of 1–500. On closure or a reduced limit, retain only the newest closed entries by original arrival order and update the unread count. All accepted active entries MUST remain accessible independently of this limit, subject to the existing Feature VII active capacity of 256. Eviction MUST preserve active sender lifecycles.
- **FR-004**: A new retained entry or changed replacement MUST be unread while the center is closed. Opening the center MUST mark all retained entries read. Arrivals and replacements while open MUST be marked read. Popup dismissal MUST mark the corresponding retained entry read. The unread count MUST represent the current retained unread entries.
- **FR-005**: The center MUST offer individual removal and clear-all. Removing an active retained notification MUST close its sender lifecycle exactly once with the user-dismissal outcome. Removing a closed entry MUST affect only history. Clear-all MUST remove all entries retained when the action begins, preserving subsequent arrivals. Empty history MUST show a comprehensible empty state.
- **FR-006**: Lumen MUST provide a configurable notification bell as a bar item, included in the built-in default right-hand bar list. Explicit user bar lists MUST be preserved. The bell MUST expose unread count and do-not-disturb state in a readable, accessible form and allow opening or closing the center. A zero count MUST be distinguishable from an unavailable service.
- **FR-007**: A do-not-disturb preference MUST suppress newly received low- and normal-urgency popups while retaining history and unread updates. It MUST default to off. A configurable critical bypass MUST default to on and apply only while the center is closed. Disabling the bypass MUST also suppress critical popups during do-not-disturb.
- **FR-008**: Do-not-disturb MUST be toggleable from the center and through user configuration. Its state MUST synchronize across bell instances and the center within one second. Explicit choices MUST persist as configuration overrides across restart.
- **FR-009**: Enabling do-not-disturb or changing critical bypass MUST suppress newly ineligible visible and waiting popups within one second, preserving started deadlines. Timed notices suppressed before display MUST begin their sender/default interval at suppression. Persistent notices MUST remain active until closed. Previously suppressed notices MUST NOT be replayed as popups when do-not-disturb ends. Existing notification identity, replacement, expiry, dismissal and focus-release semantics MUST remain correct.
- **FR-009a**: Opening the center MUST suppress all visible and waiting popups within one second, and all newly received notifications MUST appear directly in its history while open, regardless of urgency or critical bypass. Started expiry deadlines MUST be preserved and waiting timed notices MUST start their normal interval at suppression. Closing the center MUST resume the normal popup eligibility policy for subsequent arrivals without replaying suppressed notices.
- **FR-010**: Lumen MUST open at most one center at a time. Users MUST be able to open or close it using the bell or explicit `toggle-center` command, independent of whether the bar is present. The center MUST close through its close control and Escape, restoring previous keyboard focus. Opening and interacting with the center MUST require deliberate user action. Lumen MUST ship without a default binding and document a niri binding example. Existing popup `focus` behavior remains available.
- **FR-010a**: Outside-click closing MUST be configurable and default to enabled. With it enabled, clicking outside the panel on its display MUST close the center, consume the click and restore previous keyboard focus. With it disabled, outside clicks MUST pass through and leave the panel open. Other displays MUST remain interactive, and an invoking bell on another display MUST retain its relocation behavior.
- **FR-011**: The center MUST default to automatic placement inward from the invoking bell on its display. Without a bell invocation, default to the top-right of the focused available display. Users MUST be able to select all four corner and four edge-center anchors, offsets, panel dimensions and a named target display. The panel MUST remain inside the usable area, support scrolling and adapt to display scaling and four bar edges. An unavailable named display MUST fall back to the focused available display, then an available primary display if identified by the platform, then an available compositor-selected display or the first available display. Restore the configured display when it returns. A bell selects its own display only when no named target is configured.
- **FR-012**: The center and bell MUST use the active theme and shared style values. Colors and opacity, per-role typography, icon size and appearance, panel and row dimensions, corner radii, margins, padding, gaps, borders, badge appearance and placement MUST be named and overridable. Normal-sized text MUST meet 4.5:1 contrast. Live theme or valid appearance changes MUST apply within one second. Invalid overrides MUST fall back per key with a report naming the setting.
- **FR-013**: Notification contents and read state MUST remain in the running session and MUST stay out of persistent storage, diagnostics and network traffic. Only user-selected preferences may persist. The center MUST use the existing notification service as the single source of notification identity and outcomes.
- **FR-014**: Incoming notifications, history updates and do-not-disturb changes MUST preserve ordinary application focus unless the user deliberately opens or focuses a popup. The bar and other modules MUST remain usable when the notification service or center is unavailable. The center MUST report service unavailability and recover when the existing service becomes available again.

### Key Entities *(include if feature involves data)*

- **History entry** — A retained record of one logical notification, its source, text, urgency, received time, read state and whether its sender lifecycle remains active.
- **Notification center** — A scrollable view of retained entries, their read state and interruption controls.
- **Notification bell** — A configurable bar item showing unread count and do-not-disturb state and granting access to the center.
- **Notification preferences** — The user's history limit, do-not-disturb and critical-bypass preferences, placement and appearance overrides.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: In a burst of 20 accepted notices, the center contains exactly 20 distinct entries within one second of the last arrival, with correct ordering and content after popup expiry. Replacing five retained notices updates exactly those five records without duplicates. Opening the center clears unread count within one second.
- **SC-002**: In 20 removal and closure trials covering active, expired, queued, suppressed, replaced and withdrawn notifications, every applicable sender closure is reported exactly once with the correct reason. Clear-all leaves zero retained entries from its initial set, while subsequent notifications remain present.
- **SC-003**: With a closed-history limit of 100, a sequence of 150 accepted notices that expire retains exactly the newest 100 closed records and accurately counts unread entries. Send ten additional persistent notices, then reduce the limit to 10. Within one second the center retains the newest ten closed records and all ten persistent notices remain active. Restart leaves zero history entries and restores the saved interruption preference.
- **SC-004**: During a do-not-disturb trial with the center closed, all 20 ordinary notices are retained without showing popups, all five critical notices follow the configured bypass policy, and disabling do-not-disturb produces no replay. Opening the center with a full visible stack and at least two waiting notices suppresses every popup within one second and preserves started deadlines. With the center open, ten ordinary and five critical notices arrive and create zero popups; closing it produces no replay. Ten subsequently received ordinary notices follow normal popup behavior when do-not-disturb is off. Existing Feature VII expiry behavior remains within its acceptance tolerance.
- **SC-005**: In 20 open/close trials, the center opens within 250 ms in at least 19 trials, closes on Escape or deliberate dismissal, and restores previous focus in all trials. Test outside-click closing and click consumption with the setting enabled, and pass-through with the setting disabled. Test all eight anchors on single- and dual-display setups, all four automatic bar-edge placements, and named-display fallback and restoration within one second.
- **SC-006**: With two presets, light and dark wallpaper palettes, and the fallback palette, readable center and bell text meets 4.5:1 contrast and appearance changes are visible within one second. At least four of five first-time trials succeed in opening the center, finding and removing an entry, and toggling do-not-disturb within one minute.
- **SC-007**: Inspect diagnostics and isolated session directories after 20 notifications containing distinctive fixture text. No fixture contents or read state appear in retained files or diagnostics, and notification handling initiates no network activity.

## Assumptions

- The existing desktop notification service and popup lifecycle remain the foundation. The center extends Feature VII with bounded session history while preserving the previous privacy constraint on persistent contents and the accepted identical-replacement behavior.
- The user has approved extending the Quickshell-only design to bounded session history, unread state and do-not-disturb policy. This is a feature-specific exception to Constitution Principle I. The existing native notification service remains the single owner of sender lifecycles, with no separate notification backend or additional dependency required.
- This release covers passive history and interruption management. Sender actions, rich images, sounds, scheduled or per-application do-not-disturb rules, grouping, search, and history persistence across restarts are deferred.
- Opening the center marks retained notices read. Expiry and popup dismissal retain a history copy subject to the closed-history limit, while sender withdrawal of an active notice removes it. Closed-history limits, do-not-disturb and critical-bypass defaults are user-configurable.
- The bell participates in existing bar customization and respects the user's configured bar lists. The center is independently accessible through its optional command.
- Constitution check — Principles I–VIII apply through bounded data and nonblocking processing, live theming, modular ownership, failure isolation, override-only configuration, accessibility, configurable appearance and explicit keyboard focus. The plan must justify any architecture or service-boundary changes, and acceptance must include live theme, placement and focus validation.
