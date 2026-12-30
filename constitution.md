<!--
Sync Impact Report
- Version change: 2.0.0 → 2.1.0 (MINOR: mandatory feature sequencing added)
- Modified principles: none
- Added rule: Control Center must be the final feature in the development roadmap.
- Removed sections: none
- Deferred TODOs: none
-->
<!--
Sync Impact Report
- Version change: 1.1.0 → 2.0.0 (MAJOR: the keyboard rule of Principle VI is redefined, from
  "every interactive element MUST be keyboard-operable" to "keyboard use is explicit, per
  Principle VIII"; a new principle is also added)
- Modified principles: VI. Consistent, Accessible UX (the keyboard sentence now defers to VIII;
  the design-language sentence is unchanged). I, II and V were not touched.
- Added sections: Principle VIII. Explicit Keyboard Interactivity; one quality gate for it in
  Development Workflow & Quality Gates
- Removed sections: none
- Deferred TODOs: none. Which modules count as "obviously needing the keyboard" is defined in
  Principle VIII by their purpose (text entry or a prompt that is only useful with the keyboard)
  plus a mandatory declaration, so the list can grow by documented decision, not by default.
- Templates reviewed: none modified (scope guard: constitution only)
- Known conflict to resolve in a feature spec: none for Feature IV (specs/004 adds no key
  handling). Feature III's bar already meets VIII: its keys work only after the user binds
  `lumen modules call bar focus`, and its popups close on Escape.
- Earlier note (v1.1.0): specs/003-bar supports only top and bottom edges (its Assumptions
  section) while Principle VII requires four edges; specs/004 addresses it.
-->

# Lumen Constitution

## Core Principles

### I. Thin QML UI, Heavy Logic in Go

Lumen's UI layer is Quickshell (QML). QML/JavaScript MUST be limited to presentation, layout,
animation, and light glue. Any heavy or non-trivial logic (parsing, indexing and fuzzy search for
the launcher, notification storage and rules, theme/color processing, config validation and
merging, system polling, matugen orchestration) MUST live in a Go backend (daemon or helper
binaries) that QML talks to over a defined IPC boundary (e.g. Unix socket / D-Bus with a versioned,
documented protocol). Quickshell's built-in services (`Quickshell.Services.*`) MAY be used directly
when they are sufficient and cheap. Backend calls from QML MUST be asynchronous; the UI thread MUST
never block. Rationale: QML stays small and smooth, while Go gives performance, testability, and
type safety for everything that matters.

### II. Matugen-Driven Theming with Selectable Presets (NON-NEGOTIABLE)

Every color shown by Lumen MUST come from a single theme service; no component may hardcode a color
literal and all components MUST consume semantic roles (e.g. `primary`, `surface`,
`onSurfaceVariant`). The theme service MUST support two sources, selectable by the user:

1. **Wallpaper-generated**: palettes produced by matugen from the current wallpaper (all matugen
   scheme types, light and dark).
2. **Premade presets**: bundled themes such as Tokyo Night and Catppuccin (all flavors), defined
   as data files mapped to the same semantic roles.

Wallpaper or theme changes MUST apply live across the whole shell without restart or flicker. A
safe fallback palette MUST be used if matugen is missing or fails. Generated and preset palettes
MUST meet WCAG AA text contrast (the theme service MUST adjust or reject violating palettes).
Lumen SHOULD also export the active palette to external apps (GTK, Qt, terminals) through matugen
templates. Rationale: seamless wallpaper-to-UI theming is Lumen's defining feature, and presets
give users deterministic looks.

### III. Modular Components & Open Extensibility

Each shell part (bar, notification daemon, launcher, control center, OSD, lockscreen, session
menu, etc.) MUST be a self-contained module with a documented interface. Built-in components MUST
be implemented through the same public module API offered to third parties, so that anyone can
write their own modules (widgets, bar items, launcher providers, panels) without modifying Lumen's
core. The API MUST provide: a manifest (id, version, required API version, permissions, settings
schema), access to theme tokens and config, and a defined backend IPC surface. Modules MUST be
discoverable from a user directory, loadable and unloadable independently, and a crashing module
MUST NOT take down the shell or other modules. The module API MUST be versioned and documented
with at least one example module. Shared services (theme, config, system state) MUST have a single
owner. Rationale: a DE-grade shell lives or dies by its ecosystem.

### IV. Performance, Reliability & Graceful Degradation

The shell MUST remain responsive: idle CPU near zero, animations at display refresh rate, and no
unbounded memory growth across reloads. Missing services, absent hardware (battery, bluetooth), a
dead backend, or failed subprocesses MUST degrade only the affected feature, never crash or freeze
the shell; the UI MUST reconnect to a restarted backend automatically. The lockscreen and
notification daemon are critical paths and MUST fail safe (never leave the session unlocked, never
silently drop notifications). Rationale: a shell is always running; its fault is the desktop's
fault.

### V. Layered, Override-Only Configuration

Configuration MUST use layered resolution: built-in defaults → selected theme/preset → user JSON
overrides. The user's JSON file MUST contain only values the user has explicitly changed; defaults
MUST NOT be written into it. Users MUST be able to change every user-facing setting either through
a dedicated settings app or by editing the JSON file directly, and both paths MUST read and write
the same file with identical semantics (the settings app MUST write only overrides and preserve
unknown keys). Config MUST be validated against a published JSON Schema (including module-declared
schemas), hot-reloaded on change, and invalid values MUST produce clear errors while falling back
to defaults. Resetting a setting MUST remove its override. Rationale: a small, readable,
diff-friendly user file plus a friendly GUI serves both power users and newcomers.

### VI. Consistent, Accessible UX

All components MUST share one design language (spacing, radii, typography, motion tokens) defined
in a central style module that third-party modules can consume. Keyboard operation is governed by
Principle VIII. Rationale: coherent behavior matters more than per-widget novelty.

### VII. Total Customizability

Lumen MUST be as customizable as it is themeable: a user MUST be able to change any user-facing
aspect of the shell through configuration (the JSON file or the settings app, per Principle V)
without editing or rebuilding code. Every visual property MUST be a named, overridable value in
the config or theme layers; no component may fix a visual value in code that the user cannot
override. Specifically:

- **Colors**: the user MUST be able to pick a bundled preset, generate a palette from the wallpaper,
  or define their own theme (a data file mapping every semantic role, per Principle II). User
  themes MUST live in the user's directories, be selectable like presets, and be subject to the
  same contrast checks and fallback rules as any other palette.
- **Typography**: font family, weight, style, and size (for every text role in the style module)
  and any other font property the toolkit exposes MUST be configurable, globally and per text
  role.
- **Shape and spacing**: the corner radius of every element, and every margin, padding, gap and
  border width, MUST be configurable, globally through the style tokens and per component where
  the component has its own token.
- **Placement**: the user MUST be able to move every on-screen element, not only choose its
  content. The minimum sets are four edges (top, bottom, left, right) for the bar, eight anchor
  positions (four corners and the four edge centers) for notifications, and nine (the three-by-three
  grid) for the launcher. Other components MUST offer the placements that suit their kind, and a
  module MAY offer more.
- **Modules**: modules MUST follow the same rules. Every visual value in a module MUST come from
  Theme and Style tokens or from a setting the module declares in its schema, so that third-party
  modules are as customizable as bundled ones.

Defaults MUST be good without any customization, and customization MUST NOT be required. A
customization that cannot be honored (for example a font that is not installed, or a placement
that does not fit) MUST fall back to the default for that key only, with an error naming the key,
per Principle V. Rationale: a shell that people live in all day must be able to fit their taste
exactly, and a user should never have to fork the code to change how it looks.

### VIII. Explicit Keyboard Interactivity

A module MUST NOT react to the keyboard unless the user has asked for it. Keyboard use is explicit:

- **By command**: for a module to react to the keyboard, the module MUST declare a command (an IPC
  listener reachable through the module interface, for example `lumen modules call <module>
  <command>`), and the user MUST bind that command in the compositor's configuration. A module
  MUST NOT register global key bindings itself, MUST NOT take keyboard focus when it loads, on
  hover or on any event the user did not ask for, and MUST NOT ship a default key binding. Once
  the user's binding has run the command, the module MAY handle keys on the surface it then
  focuses, and MUST give the focus back (to the previously focused window) when it is dismissed.
- **Modules that obviously need the keyboard**: a module whose purpose is keyboard input, such as
  the launcher, a prompt or a search box, MAY take keyboard focus by itself when it is opened. It
  MUST be opened by an explicit command bound by the user (or by the user's own action on it), MUST
  declare in its manifest or documentation that it takes the keyboard, and MUST release the focus
  when it closes.
- **Popups**: every popup or transient panel (for example a calendar, a menu or the notification
  center) MUST be closable with the Escape key. While such a popup is open it MAY hold keyboard
  focus so that Escape reaches it, and the focus MUST return to the previously focused window when
  it closes. Pointer-only closing is not enough.
- **Documentation**: the documentation of every module MUST name its keyboard commands and say
  which ones need a binding, with an example binding for niri.

Rationale: a desktop shell that grabs keys or focus on its own steals input from the user's
applications and conflicts with their compositor bindings. Making the keyboard a deliberate,
user-owned binding keeps the compositor in charge of keys, keeps behavior predictable, and still
lets keyboard users do everything they want.

## Technical Constraints

- Target: Wayland compositors supporting layer-shell (Hyprland, Niri, Sway first-class); X11 is out
  of scope. Compositor-specific code MUST sit behind an abstraction in the Go backend so more
  compositors can be added.
- Stack: Quickshell (QML) for UI, Go for backend, matugen for wallpaper palettes, system D-Bus
  services. The notification daemon MUST implement the freedesktop Notifications spec; MPRIS,
  StatusNotifierItem, and PipeWire are the standard integrations.
- The settings app MUST be a Lumen component (themed by the same theme service), not a separate
  design system.
- Dependencies MUST be minimal, listed in the README, and degrade gracefully when optional.
  Go dependencies SHOULD prefer the standard library.
- No telemetry or network access by default; any network feature MUST be opt-in.
- Files follow XDG paths (`$XDG_CONFIG_HOME`, `$XDG_STATE_HOME`, `$XDG_CACHE_HOME`); Lumen MUST NOT
  overwrite user files outside its own directories without explicit opt-in.

## Development Workflow & Quality Gates

- Work follows Spec Kit: spec → plan → tasks → implement. Each spec MUST state which principles it
  touches.
- The Control Center MUST be Lumen's final development feature. All other planned shell features,
  including the Settings application, lockscreen and underlying system services, MUST be implemented
  and pass their acceptance gates before Control Center specification, planning or implementation
  begins. Rationale: the Control Center integrates existing system capabilities and depends on
  stable service owners, public module interfaces and configuration facilities.
- Go code MUST pass `gofmt`, `go vet`, and unit tests; backend logic (config merging, theme
  processing, notification rules, search) MUST have automated tests, and bug fixes MUST include a
  regression test or documented manual repro.
- QML MUST pass `qmllint` and `qmlformat` with no new warnings, and changes MUST be exercised in a
  real Quickshell instance.
- Theme changes MUST be verified with a light and a dark wallpaper-derived palette, at least two
  presets, and the fallback palette.
- Every spec that adds or changes a visible component MUST list its customization surface (colors,
  fonts, radius, margins and paddings, placements) and a test or documented check MUST show that
  the component takes each from tokens or settings and that changing it applies live
  (Principle VII).
- Every spec that adds or changes a module MUST list the module's keyboard commands, say whether it
  takes the keyboard implicitly (and why it obviously needs it), and list every popup it opens. A
  test or documented check MUST show that the module takes no keyboard focus until its command runs
  (unless it is a documented keyboard-input module) and that each popup closes on Escape
  (Principle VIII).
- IPC protocol and module API changes MUST be versioned and documented; breaking changes require a
  migration note.
- Commits SHOULD be small and use conventional-commit prefixes. Complexity and new dependencies MUST
  be justified in the plan (YAGNI by default).

## Governance

This constitution supersedes other practices and ad-hoc conventions in the project. Amendments
MUST be made via a documented change to this file with rationale and, for breaking changes, a
migration note. Versioning follows semantic versioning: MAJOR for removed or redefined principles,
MINOR for new principles or materially expanded guidance, PATCH for clarifications. Every spec,
plan, and review MUST include a constitution check; violations MUST be fixed or explicitly
justified in the plan's complexity section. Principles I, II, and V may only be changed by a MAJOR
version bump.

**Version**: 2.1.0 | **Ratified**: 2026-11-04 | **Last Amended**: 2026-12-29
