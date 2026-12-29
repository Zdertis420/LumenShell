import QtQuick
import "../prism/geometry.js" as ColorMath
import "Appearance.js" as Appearance

QtObject {
    required property var api
    required property var slot
    readonly property var own: api.settings.values
    readonly property var roles: api.theme.roles
    readonly property var state: api.shared
    readonly property bool available: state?.serviceState === "available"
    readonly property bool dnd: state?.doNotDisturb ?? false
    readonly property int size: Math.min(own.bellSize ?? slot.font.pixelSize, slot.thickness)
    readonly property int stroke: Math.min(own.bellStrokeWidth ?? api.style.border.thin, Math.max(1, size / 4)) // documented constant: stroke is at most one quarter of icon size.
    readonly property int padding: Math.min(own.bellPadding ?? slot.itemPadding, slot.thickness)
    readonly property int radius: own.bellRadius ?? slot.itemRadius
    readonly property int gap: own.bellGap ?? api.style.spacing.xs
    readonly property string icon: (!available ? own.bellUnavailableIcon : dnd ? own.bellDndIcon : own.bellIcon) ?? ""
    // Enumerate installed families only when a configured override needs validation.
    readonly property var installedFonts: own.bellIconFontFamily || own.bellBadgeFontFamily ? Qt.fontFamilies() : []
    readonly property bool validIconFamily: !own.bellIconFontFamily || ColorMath.familyInstalled(own.bellIconFontFamily, installedFonts)
    readonly property bool validBadgeFamily: !own.bellBadgeFontFamily || ColorMath.familyInstalled(own.bellBadgeFontFamily, installedFonts)
    readonly property string iconFamily: validIconFamily ? own.bellIconFontFamily ?? slot.font.family : slot.font.family
    readonly property string foregroundKey: !available ? "bellUnavailableRole" : dnd ? "bellDndRole" : "bellRole"
    readonly property color requestedForeground: roles[own[foregroundKey] ?? slot.textRole] ?? api.theme.onSurface
    readonly property color requestedBackground: own.bellBackgroundRole !== null ? Qt.alpha(roles[own.bellBackgroundRole] ?? api.theme.surface, own.bellBackgroundOpacity) : slot.backgroundColor
    readonly property var iconPair: Appearance.pair(requestedBackground, requestedForeground, api.theme.surface, api.theme.onSurface)
    readonly property color foreground: iconPair.foreground
    readonly property bool hasBackground: own.bellBackgroundRole !== null || iconPair.backgroundFallback
    readonly property color background: iconPair.background
    readonly property var badgePair: Appearance.pair(Qt.alpha(roles[own.bellBadgeRole] ?? api.theme.primary, 1), Qt.alpha(roles[own.bellBadgeTextRole] ?? api.theme.onPrimary, 1), api.theme.primary, api.theme.onPrimary)
    readonly property color badgeBackground: badgePair.background
    readonly property color badgeForeground: badgePair.foreground
    readonly property int badgePadding: Math.min(own.bellBadgePadding ?? api.style.spacing.xs, Math.floor(slot.thickness / 4)) // documented constant: leave half the thickness for the badge text.
    readonly property int badgeRadius: own.bellBadgeRadius ?? api.style.radius.sm
    readonly property string badgeFamily: validBadgeFamily ? own.bellBadgeFontFamily ?? slot.font.family : slot.font.family
    readonly property int badgeSize: Math.min(own.bellBadgeFontSize ?? api.style.font.caption, Math.max(1, slot.thickness - 2 * badgePadding)) // documented constant: padding is on both sides of the badge.
    readonly property int badgeWeight: own.bellBadgeFontWeight ? ColorMath.weightValue(own.bellBadgeFontWeight) : slot.font.weight
    readonly property bool badgeItalic: own.bellBadgeFontItalic ?? slot.font.italic
    property var reportedWarnings: []
    readonly property var warnings: {
        const out = [];
        if (!validIconFamily) out.push("bellIconFontFamily: configured font unavailable; using bar font");
        if (!validBadgeFamily) out.push("bellBadgeFontFamily: configured font unavailable; using bar font");
        if (iconPair.textFallback) out.push(foregroundKey + ": insufficient contrast; using readable theme fallback");
        if (iconPair.backgroundFallback) out.push("bellBackgroundRole: insufficient contrast; using readable opaque theme fallback");
        if (iconPair.backgroundFallback && own.bellBackgroundOpacity !== 1) out.push("bellBackgroundOpacity: insufficient contrast; using opaque fallback");
        if (badgePair.textFallback) out.push("bellBadgeTextRole: insufficient contrast; using readable theme fallback");
        if (badgePair.backgroundFallback) out.push("bellBadgeRole: insufficient contrast; using readable theme fallback");
        return out;
    }
    function reportWarnings() {
        for (const warning of warnings) {
            if (!reportedWarnings.includes(warning))
                api.log.warn(warning);
        }
        reportedWarnings = warnings;
    }
    onWarningsChanged: reportWarnings()
    Component.onCompleted: reportWarnings()
}
