import QtQuick
import "../prism/geometry.js" as ColorMath
import "Appearance.js" as Appearance

QtObject {
    id: look
    required property var api
    readonly property var settings: api.settings.values
    readonly property var style: api.style
    readonly property var roles: api.theme.roles
    readonly property var installedFonts: ["Heading", "Source", "Title", "Body", "Timestamp", "Control"].some(name => settings["center" + name + "FontFamily"]) ? Qt.fontFamilies() : []
    readonly property int margin: settings.centerMargin ?? style.spacing.lg
    readonly property int padding: settings.centerPadding ?? style.spacing.md
    readonly property int gap: settings.centerGap ?? style.spacing.sm
    readonly property int rowGap: settings.centerRowGap ?? style.spacing.xs
    readonly property int radius: settings.centerRadius ?? style.radius.lg
    readonly property int rowRadius: settings.centerRowRadius ?? style.radius.md
    readonly property int borderWidth: settings.centerBorderWidth ?? style.border.thin
    readonly property int rowPadding: settings.centerRowPadding ?? style.spacing.sm
    readonly property int previewLines: settings.centerBodyPreviewLines
    property var reportedWarnings: []

    function role(key, fallback, warnings, opacity = 1) {
        const chosen = settings[key] ?? fallback;
        if (roles[chosen] === undefined && roles[fallback] !== undefined)
            warnings.push(key + ": unknown theme role; using default");
        return Qt.alpha(roles[chosen] ?? roles[fallback] ?? api.theme.surface, opacity);
    }

    function resolvePair(bgKey, fgKey, bgDefault, fgDefault, opacityKey, warnings) {
        const background = role(bgKey, bgDefault, warnings, opacityKey ? settings[opacityKey] : 1);
        const foreground = role(fgKey, fgDefault, warnings);
        const pair = Appearance.pair(background, foreground, Qt.alpha(roles[bgDefault] ?? api.theme.surface, 1), Qt.alpha(roles[fgDefault] ?? api.theme.onSurface, 1));
        if (pair.backgroundFallback) {
            warnings.push(bgKey + ": insufficient contrast; using readable opaque theme fallback");
            if (opacityKey && settings[opacityKey] !== 1)
                warnings.push(opacityKey + ": insufficient contrast; using opaque fallback");
        }
        if (pair.textFallback)
            warnings.push(fgKey + ": insufficient contrast; using readable theme fallback");
        return pair;
    }

    readonly property var resolved: {
        const warnings = [];
        const surface = resolvePair("centerSurfaceRole", "centerTextRole", "surface", "onSurface", "centerSurfaceOpacity", warnings);
        const row = resolvePair("centerRowRole", "centerTextRole", "surfaceVariant", "onSurfaceVariant", "centerRowOpacity", warnings);
        const action = resolvePair("centerActionRole", "centerActionTextRole", "primary", "onPrimary", null, warnings);
        const muted = role("centerMutedRole", "onSurfaceVariant", warnings);
        const mutedSurface = Appearance.minimumContrast(muted, surface.background) >= 4.5 ? muted : surface.foreground; // documented constant: WCAG AA text threshold.
        const mutedRow = Appearance.minimumContrast(muted, row.background) >= 4.5 ? muted : row.foreground; // documented constant: WCAG AA text threshold.
        if (mutedSurface !== muted || mutedRow !== muted)
            warnings.push("centerMutedRole: insufficient contrast; using readable text fallback");
        const fonts = {};
        for (const name of ["Heading", "Source", "Title", "Body", "Timestamp", "Control"]) {
            const prefix = "center" + name;
            const requested = settings[prefix + "FontFamily"];
            const valid = !requested || ColorMath.familyInstalled(requested, installedFonts);
            if (!valid)
                warnings.push(prefix + "FontFamily: configured font unavailable; using shared font");
            fonts[name] = {family: valid && requested ? requested : style.font.family,
                           pixelSize: settings[prefix + "FontSize"] ?? (name === "Heading" ? style.font.title : name === "Source" || name === "Timestamp" ? style.font.caption : style.font.body),
                           weight: settings[prefix + "FontWeight"] ? ColorMath.weightValue(settings[prefix + "FontWeight"]) : name === "Heading" || name === "Title" ? style.font.weightBold : style.font.weightRegular,
                           italic: settings[prefix + "FontItalic"] ?? false};
        }
        return {surface, row, action, mutedSurface, mutedRow, fonts, warnings,
                border: role("centerBorderRole", "outline", warnings),
                unread: role("centerUnreadRole", "primary", warnings),
                critical: role("centerCriticalRole", "error", warnings)};
    }

    function reportWarnings(): void {
        for (const warning of resolved.warnings) {
            if (!reportedWarnings.includes(warning))
                api.log.warn(warning);
        }
        reportedWarnings = resolved.warnings;
    }
    onResolvedChanged: reportWarnings()
    Component.onCompleted: reportWarnings()
}
