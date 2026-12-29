# Feature Specification: Feature VII — Desktop Notifications

**Feature Branch**: Current branch (`main`)

**Created**: 2026-12-06

**Status**: Complete

**Input**: Receive desktop notifications, show themed popups, handle expiry and dismissal, and let users choose where popups appear.

## Clarifications

### Session 2026-12-06

- Q: What should happen when a critical notification arrives and all popup slots are full? → A: Show it immediately by moving the oldest visible noncritical notice back to the queue with its deadline intact. If every visible notice is critical, queue the new notice.

### Session 2026-12-28

- Q: Must a replacement with identical notification properties restart its expiry timer? → A: No. Use Quickshell's native notification service; an identical replacement keeps the existing deadline when Quickshell emits no property-change signal.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Read application notices (Priority: P1)

As a desktop user, I want to see timely application notices without interrupting my work.

**Why this priority**: Receiving and seeing a notice is the core of the feature.

**Independent Test**: Send a notice while typing in another window.

1. **Given** Lumen is serving notifications, **When** an application sends a notice, **Then** a themed popup shows its source, summary, and body while typing continues in the previous window.
2. **Given** a visible notice, **When** its sender replaces it, **Then** the content updates in place. A theme change restyles the visible popup within one second.
3. **Given** a full stack, **When** two more noncritical notices arrive, **Then** they wait in arrival order and get their full display time once shown.
4. **Given** a full stack with a noncritical notice, **When** a critical notice arrives, **Then** it takes the oldest visible noncritical notice's slot. The displaced notice keeps its original deadline and rejoins the queue in its original arrival order. If all visible notices are critical, the new notice waits in arrival order.

### User Story 2 - Clear notices (Priority: P1)

As a desktop user, I want timed notices to clear automatically and want to dismiss notices I have read.

**Why this priority**: Notices should remain long enough to read and then free up space.

**Independent Test**: Send timed and persistent notices, wait for the first to expire, and dismiss the second.

1. **Given** timed and persistent notices, **When** the timed notice expires, **Then** only it closes and the sender receives an expiry outcome.
2. **Given** a visible notice, **When** the user clicks dismiss, **Then** only that notice closes with one user dismissal outcome.
3. **Given** a user binding for the notification focus command, **When** the user invokes it and presses Escape, **Then** the focused popup closes and the previous window regains focus.
4. **Given** a waiting or visible notice, **When** its sender withdraws it, **Then** it is removed with a sender withdrawal outcome.

### User Story 3 - Choose popup placement (Priority: P2)

As a desktop user, I want popups to fit my displays and keep clear of my bar.

**Why this priority**: Placement lets users keep notices outside their primary work area.

**Independent Test**: Change placement while a popup is visible, then disconnect the selected display.

1. **Given** a bar reserves screen space, **When** the user selects each of the eight anchors, **Then** visible popups move to the chosen anchor inside the usable area.
2. **Given** a named target display, **When** it disconnects, **Then** visible popups move to the fallback display, keep their deadlines, and Lumen reports the unavailable setting.
3. **Given** two valid overrides, **When** one becomes invalid, **Then** only that value falls back and the report names it.

### Edge Cases

- Empty bodies are allowed. A missing source label displays “Unknown application”. Long text wraps and truncates within the popup. Unsupported formatting displays as plain text.
- An unknown replacement identifier creates a new notice. A replacement that changes a visible notice's properties restarts its timeout. An identical replacement may keep the existing deadline. If closure events coincide, the first determines the single reported outcome.
- Lumen reports a competing notification service and leaves it running. New popups wait when no display is available.
- If fewer popups fit after a display change, excess notices wait. Notices already shown retain their deadlines.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Lumen MUST receive standard desktop notifications and report when another service prevents it from receiving them.
- **FR-002**: Popups MUST show the available application name, summary, and body using the active theme. Theme changes MUST apply within one second. Normal-sized text MUST meet 4.5:1 contrast.
- **FR-003**: The configurable stack MUST default to three visible notices. Excess notices MUST wait in arrival order. When a critical notice arrives and the stack is full, it MUST immediately take the oldest visible noncritical notice's slot if one exists. The displaced notice MUST rejoin the queue in its original arrival order and retain its deadline, expiring there if necessary. If every visible notice is critical, the new notice MUST wait in arrival order. The initial display timer MUST start when a notice first appears.
- **FR-004**: A sender MUST be able to replace or withdraw a waiting or visible notice. Each closure MUST produce one outcome identifying expiry, user dismissal, or sender withdrawal.
- **FR-005**: Lumen MUST honor positive sender timeouts and keep notices with a zero timeout until closed. An unspecified timeout MUST use the configurable default of five seconds. Critical notices with an unspecified timeout MUST stay until closed.
- **FR-005a**: Users MUST be able to enable a remaining-time indicator as text, a line or a circular countdown. It defaults to disabled, appears only for timed popups, follows the existing expiry deadline, and updates when a visible replacement restarts that deadline. Changing the indicator MUST preserve the deadline.
- **FR-006**: Each popup MUST offer pointer dismissal. Delivery MUST preserve keyboard focus. An explicit `focus` command MUST focus the newest visible notice when one exists. Escape MUST dismiss the focused popup. When the focused notice leaves the visible stack for any reason, the previous window MUST regain focus. Lumen MUST ship without a default binding and document a niri binding example.
- **FR-007**: Users MUST be able to choose all four corner and four edge-center anchors, offsets, and a target display. The default MUST be top-right on the focused display when the first popup appears. Keep that display until the stack empties unless placement changes or the display disappears. Fall back to the focused available display, then the primary available display. Restore a named target when it returns.
- **FR-008**: Placement changes MUST apply within one second and preserve active deadlines. The stack MUST fit inside the usable display area, grow inward from top and bottom anchors, and center vertically at side centers.
- **FR-009**: Popup colors, text styling, dimensions, shape, spacing, and borders MUST use named, overridable theme or configuration values. Invalid or unavailable overrides MUST fall back per key with a report naming the setting.
- **FR-010**: Notice contents MUST stay within the running session and out of diagnostics and persistent history. The notification feature MUST initiate no network activity.

### Key Entities *(include if feature involves data)*

- **Notification** — Application notice with identity, content, urgency, timeout, and waiting, visible, or closed state.
- **Popup stack** — Ordered visible notices on one display plus notices waiting for space.
- **Notification preferences** — Saved defaults for expiry, stack size, placement, and appearance.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: At least 19 of 20 notices sent to an idle desktop with stack space appear within 250 ms. All 20 preserve the current keyboard focus.
- **SC-002**: In 20 trials covering replacement, expiry, dismissal, and withdrawal, each closure produces one correct outcome. Notices with a five-second timeout disappear within 250 ms of their deadline.
- **SC-003**: All eight anchors keep popups inside the usable area on single- and dual-display setups. Placement changes and display fallback take effect within one second.
- **SC-004**: A burst of 10 timed noncritical notices delivers all 10 once, in arrival order, with at most three visible and a full display interval for each. In a separate full-stack trial, a critical notice appears within 250 ms, the displaced notice retains its deadline, and a critical notice waits when all three visible notices are critical.
- **SC-005**: At least four of five first-time trials succeed in dismissing a notice and finding the placement preference in under one minute, using the documentation if needed.

## Assumptions

- Application compatibility follows the [Freedesktop Desktop Notifications Specification](https://specifications.freedesktop.org/notification/latest/).
- The first release covers passive text popups and their lifecycle. History, notification center, bar bell, do-not-disturb rules, sender actions, rich images, and sounds are deferred.
- One active notification service receives notices per session. Pending notices may be lost on service restart.
- The root constitution supplies project requirements. The feature touches Principles I–VIII through module isolation, shared theming, failure reporting, configuration, readability, placement, and explicit keyboard focus.
