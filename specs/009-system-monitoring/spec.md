# Feature Specification: System Monitoring Bar Modules

**Feature Branch**: `main`

**Created**: 2026-12-29

**Status**: Complete

**Input**: User description: "Feature IX. System monitoring bar modules. Modules should be able to show CPU load, temps amd fans speed, GPU load, temps and fans speed, available RAM and swap, available disk space."

**Constitution principles touched**: I (nonblocking system monitoring), II (shared theme), III (public module contributions and shared system state), IV (efficient sampling and isolated failures), V (layered configuration), VI (consistent readable presentation), VII (customizable appearance and placement), VIII (explicit keyboard interactivity).

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Monitor CPU activity and cooling (Priority: P1)

As a desktop user, I want to see CPU utilization, temperature and fan speed on my bar so I can tell whether the processor is busy or its cooling needs attention.

**Why this priority**: CPU activity and cooling are useful indicators of system health during everyday work and sustained workloads.

**Independent Test**: Add the three CPU items, run a CPU-intensive workload, and compare the readings with the system's available monitoring readings.

**Acceptance Scenarios**:

1. **Given** a working CPU utilization source, **When** processor activity changes, **Then** the CPU load item updates with overall utilization as a percentage of total logical processor capacity.
2. **Given** readable CPU temperature and associated fan sensors, **When** I add their respective items, **Then** the bar shows the selected temperature in degrees Celsius and the selected fan's rotational speed in RPM.
3. **Given** multiple identifiable CPU or cooling sensors, **When** I select another sensor, **Then** the corresponding item updates to show the newly selected sensor's value.
4. **Given** CPU load is readable but a temperature or fan sensor is absent, **When** monitoring starts, **Then** CPU load remains available and the affected item clearly indicates unavailability.

---

### User Story 2 - Monitor GPU activity and cooling (Priority: P1)

As a desktop user, I want GPU utilization, temperature and fan speed for the graphics device I use so I can observe rendering workloads and cooling.

**Why this priority**: GPU workloads and thermal behavior can differ significantly from CPU workloads, particularly on systems with dedicated graphics.

**Independent Test**: On a system with readable GPU metrics, add the three GPU items and change graphics workload. On a multi-GPU system, select a different graphics device and compare readings.

**Acceptance Scenarios**:

1. **Given** a GPU reporting utilization, temperature and fan speed, **When** its workload or cooling changes, **Then** the three items show current readings for that GPU with their respective units.
2. **Given** integrated and discrete GPUs, **When** I select a particular device and, where applicable, a specific sensor, **Then** the item uses that selection consistently across refreshes and displays.
3. **Given** a GPU that reports temperature and utilization but has no readable fan speed, **When** I display its metrics, **Then** those two readings remain useful and fan speed is marked unavailable.
4. **Given** a selected GPU disconnects or its readings stop responding, **When** it returns and reports valid readings, **Then** the affected items recover automatically.

---

### User Story 3 - See available memory and storage (Priority: P1)

As a desktop user, I want to see the RAM, swap and disk space still available to me so I can identify resource pressure before running out of capacity.

**Why this priority**: Available capacity directly informs whether the user can launch applications or save more files.

**Independent Test**: Add memory, swap and disk items, allocate and release memory, write and remove a test file on the selected filesystem, and compare the available capacity readings with system measurements.

**Acceptance Scenarios**:

1. **Given** a system reporting total and available RAM, **When** I allocate and release memory, **Then** the RAM item displays the current available amount, including memory reclaimable for applications as reported by the system.
2. **Given** enabled swap space, **When** swap usage changes, **Then** the swap item shows total unused swap capacity across enabled swap areas.
3. **Given** no configured swap, **When** I view the swap item, **Then** it indicates that swap is disabled. A configured but fully used swap area instead displays zero available capacity.
4. **Given** the default monitored filesystem or my selected local filesystem, **When** I create or remove files, **Then** its item reflects the space available for ordinary users. Selecting another mounted filesystem changes the reported capacity to that filesystem.
5. **Given** a selected removable filesystem is unmounted, **When** it is mounted again at the selected location, **Then** its item recovers without restart and reports the correct filesystem.

---

### User Story 4 - Personalize monitoring and keep the bar responsive (Priority: P2)

As a desktop user, I want to choose which metrics appear, their positions, refresh rates and appearance so monitoring fits my desktop without interfering with my work.

**Why this priority**: Different systems expose different resources, and continuously updating items must fit the established bar layout and remain inexpensive.

**Independent Test**: Place the items on two bars, change the theme and bar edge, adjust monitoring settings, simulate a failed reading, and remove all monitoring items while an application has focus.

**Acceptance Scenarios**:

1. **Given** the existing bar lists, **When** I add, reorder or remove any monitoring item, **Then** only the selected items appear in the requested order and positions on the relevant bars.
2. **Given** the same metric is visible on several displays, **When** readings update, **Then** the displays show the same measurement for the same source, and adding a display does not multiply collection work for it.
3. **Given** monitoring items on each of the four bar edges, **When** I change the bar style or item appearance settings, **Then** the items remain readable and reflect those changes live, subject to the existing bar overflow rules.
4. **Given** an invalid refresh interval or appearance override alongside a valid override, **When** configuration reloads, **Then** only the invalid setting falls back with a diagnostic naming its key.
5. **Given** a source fails or returns invalid data, **When** I continue using other modules or applications, **Then** only the affected readings become unavailable and keyboard focus stays with my application.
6. **Given** monitoring items have been removed from all configured bars or their modules disabled, **When** no remaining item needs their readings, **Then** collection for those sources stops within one configured refresh interval.

### Edge Cases

- A legitimate utilization of 0% or fan speed of 0 RPM, including a fan stopped by its own controller, is a valid measurement. Missing readings, unsupported units, permission failures and stale values have an explicit unavailable state.
- CPU utilization requires a valid measurement interval. During initialization or after counter resets, indicate that data is not yet available until a valid interval has elapsed.
- A temperature sensor may have a valid negative value. Reject malformed, nonfinite or otherwise invalid readings without replacing them with plausible-looking zero values.
- Some cooling fans are shared or cannot reliably be associated with a CPU or GPU. Automatic selection uses only identifiable associated readings. Users may explicitly choose an identifiable fan for CPU or GPU monitoring when automatic association is unavailable.
- A GPU may expose only relative fan speed. Show its percentage with a percent sign when RPM is unavailable, rather than inventing a conversion.
- When a user-specified source is missing, keep that selection and indicate unavailability until it returns. Automatic selections may choose another suitable available source with its identity updated.
- A selected disk location must refer to a currently mounted local filesystem. A former mount point that now belongs to its parent filesystem must not silently report the parent's capacity.
- A filesystem with zero available bytes is valid. An unreadable filesystem or missing capacity reading is unavailable. An unavailable source must not prevent other sources from refreshing.
- Bars may be hidden, disabled, disconnected or rebuilt during a refresh. Removed items release their monitoring demand, and restored items obtain fresh data without duplicating collection.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: Lumen MUST provide nine independently selectable monitoring bar items for CPU load, CPU temperature, CPU fan speed, GPU load, GPU temperature, GPU fan speed, available RAM, available swap and available disk space. They MUST participate in the existing public module and bar contribution interface, support enabling and disabling, and be selectable and orderable in the existing three bar lists. The existing default lists and explicit user layouts MUST be preserved until the user selects monitoring items.
- **FR-002**: CPU load MUST show overall busy time as a percentage of the total capacity of the logical processors during the most recent valid measurement interval, from 0% to 100%. The item MUST distinguish initialization and invalid measurements from valid zero load.
- **FR-003**: CPU temperature MUST show an identifiable CPU temperature reading in degrees Celsius by default. CPU fan speed MUST show an identifiable cooling fan reading in RPM. Where hardware provides multiple identifiable readings, users MUST be able to select them independently. Automatic selection MUST prefer a CPU package or equivalent processor-wide sensor for temperature, and an identifiable CPU cooling fan for speed. When no suitable automatic source exists, show an unavailable state.
- **FR-004**: GPU load MUST show the reported graphics utilization percentage (0–100%) of the selected GPU. GPU temperature MUST show a reported temperature for that GPU in degrees Celsius by default. GPU fan speed MUST show RPM when available and a clearly labeled fan-speed percentage when only that relative measurement is available. Each item MUST be independently usable when the other metrics are unavailable.
- **FR-005**: GPU items MUST support explicit selection of any locally identifiable GPU with accessible readings, including integrated and discrete devices, and selection of identifiable temperature or fan sensors where multiple readings exist. Automatic selection MUST use the same GPU for all three default GPU items, chosen deterministically from the GPUs exposing at least one requested metric. Source identities and selection values MUST be discoverable through documented user-facing instructions. Explicit source selections MUST be retained through reloads and restarts. A missing selected device or sensor MUST be reported as unavailable until that source returns.
- **FR-006**: RAM MUST show available physical memory, using the system-reported estimate of memory available for applications including reclaimable memory. Swap MUST show unused capacity summed across enabled swap areas, including compressed swap devices, when reported by the system. The swap item MUST distinguish disabled swap from zero free capacity and unavailable data.
- **FR-007**: Disk space MUST show capacity available to ordinary users on a selected mounted local filesystem, including the effect of reserved space where reported. The default selection MUST be the root filesystem. Users MUST be able to select another mounted local filesystem by its mount location, including removable storage. A missing or unreadable selected mount MUST be marked unavailable and MUST NOT silently change to another filesystem.
- **FR-008**: All items MUST identify their metric and unit in a readable form. Capacity items MUST support available amount in automatically scaled binary units (default), available percentage and available amount alongside total capacity. Temperature items MUST support Celsius and Fahrenheit. Users MUST be able to configure displayed labels and numeric precision. A displayed percentage of available capacity MUST use available capacity divided by the corresponding total, and MUST be unavailable if total capacity is unknown or zero. The relevant device, sensor or mount identity MUST be included in the documented meaning of the displayed reading. Users selecting a source MUST be able to confirm its identity in the item's presentation through a configurable source label.
- **FR-009**: Each metric MUST refresh automatically while at least one active, configured item requires it. The default refresh interval MUST be two seconds, with a configurable whole-second interval from 1 to 60 seconds per item. Identical source measurements MUST be shared across displays and consumers, with collection meeting the fastest required interval. Collection MUST be suspended for sources with no remaining active demand. All monitoring work MUST preserve responsive user interaction.
- **FR-010**: Valid readings MUST appear within two configured refresh intervals after demand begins. A failed, missing or invalid reading MUST be marked unavailable by the next refresh deadline following the failure, and a reading older than two configured refresh intervals MUST NOT be presented as current. An unavailable item MUST show a distinguishable text state by default, with a user-configurable option to hide it. Unavailability MUST be isolated to the affected source or metric. Valid readings MUST recover automatically within two refresh intervals after a source becomes readable again.
- **FR-011**: Monitoring MUST work with the locally available system readings on Lumen's supported desktop systems without requiring elevated privileges, network access, or hardware control permissions. Normal absence of optional hardware or a sensor MUST NOT generate repetitive errors. An explicitly configured inaccessible source MUST have a comprehensible diagnostic. Monitoring MUST have one shared owner for each system measurement and MUST make readings available through the documented module interface for other authorized consumers.
- **FR-012**: Every monitoring setting MUST support the existing layered, override-only configuration rules, validated defaults, live reload and per-key fallback. Invalid settings MUST identify the affected key in diagnostics. Resetting a setting MUST remove its override. Existing unknown keys and unrelated settings MUST be preserved.
- **FR-013**: Items MUST inherit the active theme and shared style and support overridable visual values. The customization surface MUST include metric and source labels, value and unit formatting, optional icon visibility and appearance, text and background theme roles, opacity, font family, size, weight and style, item dimensions, corner radii, margins, padding, gaps, borders, alignment and placement in the bar lists. Items MUST adapt to horizontal and vertical bars, all existing bar styles and display scales. Valid theme, layout and appearance changes MUST apply within one second. Normal-sized text MUST meet 4.5:1 contrast under the standard theme checks.
- **FR-014**: All nine items MUST be passive indicators. They have no keyboard commands, take no implicit keyboard focus and open no popups. Documentation MUST state these behaviors and explain the existing bar's explicit keyboard focus command with a niri binding example. Loading, hovering, refreshing and removing an item MUST leave application focus unchanged.
- **FR-015**: User-facing documentation MUST describe all nine items, their metric meanings, supported units, defaults, source selection, refresh behavior, availability states and settings. It MUST provide examples of adding the items individually to existing bar lists and identifying available sources, including systems where hardware provides only partial metrics.

### Key Entities *(include if feature involves data)*

- **Monitoring item**: A configurable bar contribution representing one metric, with its source selection, refresh interval, formatting, appearance and placement.
- **Monitoring source**: An identifiable processor-wide, GPU, sensor, memory, swap or mounted-filesystem resource with its available measurements and units.
- **Measurement**: A value, unit, source identity, observation time and availability state for a metric. Capacity measurements also carry total capacity when available.
- **Monitoring settings**: User choices for metric placement, source, refresh interval, display format, unavailable behavior and appearance.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: On a machine with readable sources, each of the nine items displays its expected metric on its own and alongside the others. Across ten matched observation intervals, CPU load and GPU load agree with the corresponding system readings within five percentage points, temperatures within 1 °C, fan speed within 1% of full relative scale or 50 RPM, as applicable, and available RAM, swap and disk capacity within 2% of total capacity or the configured rounding increment, whichever is larger. Compare readings taken over matching intervals and using the stated metric definitions.
- **SC-002**: With the default two-second interval, available readings appear within four seconds of adding an item. On ten trials each of source failure and restoration, the affected item indicates unavailability by the required deadline and displays fresh readings within four seconds of restoration. Unaffected items continue refreshing. Test zero load, zero fan speed, disabled swap, full swap, full disk, multiple GPU/sensor selection and removable mount removal and return.
- **SC-003**: At least four of five first-time user trials complete adding CPU load, available RAM and a selected disk item, and identify the meaning and unit of each displayed value, within five minutes using the documentation.
- **SC-004**: Change every customization category on each item and verify live appearance within one second. Exercise top, bottom, left and right bars in all existing styles, two display scales, two presets, light and dark wallpaper-derived palettes, and the fallback palette. Normal-sized text meets 4.5:1 contrast and default items fit the bar thickness with ordinary overflow handling.
- **SC-005**: With all nine items refreshing every two seconds over five idle minutes, additional average CPU consumption from Lumen and its monitoring work stays below 2% of one logical CPU on a representative supported desktop with readable local sources. Adding a second display with identical items does not increase measurement collection count for those sources. After removing all items, collection stops within the configured interval.
- **SC-006**: During 100 consecutive add/remove or source-selection changes, no duplicate item or abandoned collection remains, and memory use after the final settled configuration stays within 12% of the same configuration measured after the first change. In 20 monitoring and configuration trials while another application holds focus, focus never moves implicitly and existing bar interactions remain usable.
- **SC-007**: With valid and invalid overrides combined, every valid setting applies, every invalid key is reported and falls back individually, and repeated reset/reload cycles leave only explicitly chosen overrides in the user configuration. Source selection persists across restart and absent hardware does not prevent other bar items from loading.

## Assumptions

- The feature builds on the existing module, bar and bar customization features (II–IV), including their supported display placement and overflow behavior.
- Nine independently configurable indicators provide the initial scope. Monitoring is opt-in through the bar lists, with default refresh every two seconds and an explicit unavailable state.
- CPU load is an aggregate across logical processors. Individual per-core load, per-process monitoring, GPU memory, network monitoring, historical charts, notifications, alarms, hardware control and remote filesystem monitoring are outside the initial feature.
- Hardware support depends on readings the local system exposes to an ordinary user. Different vendors, integrated graphics and fan controllers may expose different metric subsets. The feature supports discovery and selection of readable sources, with explicit degradation for absent metrics.
- Readings are current session data. Only user-selected settings persist. Monitoring does not collect or transmit telemetry.
- Constitution check — Principles I–VIII apply. The plan must preserve existing architecture, assign nonblocking monitoring a single owner, and document any public interface changes. Acceptance must include real bar integration, bounded resource consumption, per-key live customization, theme contrast, four-edge placement and passive keyboard behavior.
