pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../prism/geometry.js" as ColorMath

PanelWindow {
    id: win

    required property var api
    property var wantedScreen
    property list<Notice> notices: []
    property Notice focusedNotice: null
    signal dismissFocused()

    readonly property var settings: api.settings.values
    readonly property var style: api.style
    readonly property var roles: api.theme.roles
    readonly property var actualScreen: screen
    readonly property int margin: Math.min(settings.margin ?? style.spacing.lg, Math.max(0, Math.floor((Math.min(width, height) - 1) / 2))) // documented constant: two opposing margins.
    readonly property int gap: settings.gap ?? style.spacing.sm
    readonly property int popupWidth: Math.max(0, Math.min(settings.width, width - 2 * margin)) // documented constant: two opposing margins.
    readonly property int popupHeight: Math.max(0, Math.min(settings.height, height - 2 * margin)) // documented constant: two opposing margins.
    readonly property int geometryCapacity: popupWidth > 0 && popupHeight > 0 ? Math.min(settings.maxVisible, Math.floor((height - 2 * margin + gap) / (popupHeight + gap))) : 0 // documented constant: two opposing margins.
    property int capacity: 0
    readonly property int settleMs: 50 // documented constant: allow layer-shell geometry to settle.
    readonly property bool reverseStack: settings.anchor.startsWith("bottom")
    readonly property real baseX: settings.anchor.endsWith("left") || settings.anchor.startsWith("left") ? margin : settings.anchor.endsWith("right") || settings.anchor.startsWith("right") ? width - margin - popupWidth : (width - popupWidth) / 2 // documented constant: center horizontally.
    readonly property real baseY: reverseStack ? height - margin - stack.height : settings.anchor.startsWith("top") ? margin : (height - stack.height) / 2 // documented constant: center vertically.
    readonly property bool validOffsetX: baseX + settings.offsetX >= 0 && baseX + settings.offsetX + popupWidth <= width
    readonly property bool validOffsetY: baseY + settings.offsetY >= 0 && baseY + settings.offsetY + stack.height <= height
    readonly property color requestedSurface: roles[settings.surfaceRole] ?? roles.surface
    readonly property color requestedText: roles[settings.textRole] ?? roles.onSurface
    readonly property real minimumContrast: 4.5 // documented constant: WCAG AA normal-text contrast.
    readonly property bool textFitsSurface: ColorMath.contrast(requestedText, requestedSurface) >= minimumContrast
    readonly property bool fallbackFitsSurface: ColorMath.contrast(roles.onSurface, requestedSurface) >= minimumContrast
    readonly property bool textFitsFallbackSurface: ColorMath.contrast(requestedText, roles.surface) >= minimumContrast
    readonly property color surfaceColor: textFitsSurface || fallbackFitsSurface ? requestedSurface : roles.surface
    readonly property bool useRequestedText: textFitsSurface || (!fallbackFitsSurface && textFitsFallbackSurface)
    readonly property color textColor: useRequestedText ? requestedText : roles.onSurface
    readonly property color requestedTimerColor: roles[settings.timerRole] ?? roles.primary
    readonly property bool timerTextFitsSurface: ColorMath.contrast(requestedTimerColor, surfaceColor) >= minimumContrast
    readonly property color timerColor: settings.timerStyle === "text" && !timerTextFitsSurface ? textColor : requestedTimerColor
    readonly property color timerTrackColor: roles[settings.timerTrackRole] ?? roles.surfaceVariant
    readonly property var installedFonts: Qt.fontFamilies()
    readonly property string fontFamily: settings.fontFamily && ColorMath.familyInstalled(settings.fontFamily, installedFonts) ? settings.fontFamily : style.font.family
    readonly property var fonts: {
        const result = {};
        for (const role of ["source", "title", "body", "control", "timer"]) {
            const family = settings[role + "FontFamily"];
            const weight = settings[role + "FontWeight"];
            result[role] = {
                family: family && ColorMath.familyInstalled(family, installedFonts) ? family : fontFamily,
                weight: weight ? ColorMath.weightValue(weight) : (role === "title" ? style.font.weightBold : style.font.weightRegular),
                italic: settings[role + "FontItalic"]
            };
        }
        return result;
    }
    readonly property var configurationWarnings: {
        const warnings = [];
        for (const key of ["surfaceRole", "textRole", "borderRole", "criticalRole", "timerRole", "timerTrackRole"]) {
            if (roles[settings[key]] === undefined)
                warnings.push(key + ": unknown theme role; using default");
        }
        if (settings.fontFamily && fontFamily !== settings.fontFamily)
            warnings.push("fontFamily: configured font is unavailable; using default");
        for (const role of ["source", "title", "body", "control", "timer"]) {
            const key = role + "FontFamily";
            if (settings[key] && fonts[role].family !== settings[key])
                warnings.push(key + ": configured font is unavailable; using default");
        }
        if (!useRequestedText)
            warnings.push("textRole: insufficient contrast; using default");
        if (!textFitsSurface && !fallbackFitsSurface)
            warnings.push("surfaceRole: insufficient contrast; using default");
        if (settings.timerStyle === "text" && !timerTextFitsSurface)
            warnings.push("timerRole: insufficient text contrast; using readable text color");
        if (capacity > 0 && notices.length && !fitTimer.running) {
            if (!validOffsetX)
                warnings.push("offsetX: popup offset does not fit the output");
            if (!validOffsetY)
                warnings.push("offsetY: popup offset does not fit the output");
        }
        return warnings;
    }
    property var reportedWarnings: []

    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "lumen-notifications"
    WlrLayershell.keyboardFocus: focusedNotice ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // A null output delegates placement to niri, including when a named output disappears.
    screen: wantedScreen ?? null

    mask: Region {
        item: stack
    }

    function present(): void {
        if (visible && capacity > 0 && !fitTimer.running) {
            for (const notice of notices)
                notice.present();
        }
    }

    function reportFit(): void {
        if (!visible || !notices.length || fitTimer.running)
            return;
        api.log.debug("notification stack fit", {
            visible: notices.length,
            capacity: capacity,
            countLimited: capacity === settings.maxVisible,
            geometryLimited: capacity < settings.maxVisible,
            anchor: settings.anchor,
            screen: actualScreen?.name ?? "",
            x: stack.x,
            y: stack.y,
            width: stack.width,
            height: stack.height,
            availableWidth: width,
            availableHeight: height,
            textContrast: ColorMath.contrast(textColor, surfaceColor)
        });
    }

    function reportWarnings(): void {
        for (const warning of configurationWarnings) {
            if (!reportedWarnings.includes(warning))
                api.log.warn(warning);
        }
        reportedWarnings = configurationWarnings;
    }

    Timer {
        id: fitTimer

        interval: win.settleMs
        onTriggered: {
            win.capacity = win.geometryCapacity;
            Qt.callLater(win.present);
            Qt.callLater(win.reportFit);
        }
    }

    onNoticesChanged: {
        Qt.callLater(win.present);
        Qt.callLater(win.reportFit);
    }
    onVisibleChanged: {
        if (visible)
            fitTimer.restart();
    }
    onWidthChanged: fitTimer.restart()
    onHeightChanged: fitTimer.restart()
    onScreenChanged: fitTimer.restart()
    onGeometryCapacityChanged: fitTimer.restart()
    onCapacityChanged: Qt.callLater(win.reportFit)
    onSurfaceColorChanged: Qt.callLater(win.reportFit)
    onTextColorChanged: Qt.callLater(win.reportFit)
    onConfigurationWarningsChanged: Qt.callLater(win.reportWarnings)
    Component.onCompleted: {
        fitTimer.restart();
        Qt.callLater(win.reportWarnings);
    }
    onFocusedNoticeChanged: {
        if (focusedNotice)
            stack.forceActiveFocus();
    }

    Item {
        id: stack

        x: win.baseX + (win.validOffsetX ? win.settings.offsetX : 0)
        y: win.baseY + (win.validOffsetY ? win.settings.offsetY : 0)
        width: win.popupWidth
        height: Math.max(0, win.notices.length * (win.popupHeight + win.gap) - win.gap)

        onXChanged: Qt.callLater(win.reportFit)
        onYChanged: Qt.callLater(win.reportFit)
        onWidthChanged: Qt.callLater(win.reportFit)
        onHeightChanged: Qt.callLater(win.reportFit)

        Keys.onEscapePressed: {
            if (win.focusedNotice)
                win.dismissFocused();
        }

        Repeater {
            model: win.notices

            delegate: NotificationPopup {
                required property int index
                required property Notice modelData

                notice: modelData
                settings: win.settings
                style: win.style
                fonts: win.fonts
                surfaceColor: win.surfaceColor
                textColor: win.textColor
                timerColor: win.timerColor
                timerTrackColor: win.timerTrackColor
                outlineColor: notice.critical ? (win.roles[settings.criticalRole] ?? win.roles.error) : (win.roles[settings.borderRole] ?? win.roles.outline)
                selected: notice === win.focusedNotice
                width: win.popupWidth
                height: win.popupHeight
                y: (win.reverseStack ? win.notices.length - 1 - index : index) * (height + win.gap)
            }
        }
    }
}
