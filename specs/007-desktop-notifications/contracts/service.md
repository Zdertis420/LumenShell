# Contract: Notification Service

Lumen instantiates Quickshell's `NotificationServer` for the standard session-bus notification interface. It advertises body text and renders text as plain text. The native server owns D-Bus identity allocation, replacement, withdrawal, close signaling, and session name conflict recovery.

A Lumen notice starts a timer on first presentation. Positive timeouts use sender milliseconds. Zero is persistent. A negative timeout uses the configured default, except for critical urgency, which remains until closed. Expiry calls `Notification.expire()`; user dismissal calls `Notification.dismiss()`. The native close signal removes all references from the visible stack and arrival queue.

An observable change to a visible native notification restarts its timer. Identical replacements can leave the deadline unchanged because Quickshell does not expose a replacement event for them. The user accepted this native-service limitation on 2026-12-28.

On every critical arrival, a full stack gives the oldest visible noncritical notice's slot to the newcomer. The displaced notice keeps its original arrival position and expiry timer. Critical arrivals wait in arrival order when every slot is critical.

The active list is bounded to 256 notices. Excess notices are declined through Quickshell's untracked-notification behavior and the module emits a content-free warning. Quickshell reports competing service ownership in its logs and retries when the owner releases the name.

[Freedesktop protocol](https://specifications.freedesktop.org/notification/latest/protocol.html) · [Quickshell Notification](https://quickshell.org/docs/v0.3.2/types/Quickshell.Services.Notifications/Notification/)
