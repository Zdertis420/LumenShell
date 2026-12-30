import QtQuick

QtObject {
    id: look
    required property var api
    property var slot
    readonly property var own: api.settings.values
    readonly property var roles: api.theme.roles
    readonly property var barFont: slot?.font
    readonly property bool vertical: slot?.vertical ?? false
    readonly property int thickness: slot?.thickness ?? api.style.font.body
    readonly property int margin: own.margin ?? 0
    readonly property int padding: own.padding ?? slot?.itemPadding ?? api.style.spacing.md
    readonly property int crossPadding: Math.min(own.crossPadding ?? 0, Math.floor(thickness / 2)) // documented constant: two sides
    readonly property int radius: own.radius ?? slot?.itemRadius ?? api.style.radius.sm
    readonly property int gap: own.gap ?? api.style.spacing.xs
    readonly property int borderWidth: own.borderWidth ?? 0
    readonly property color borderColor: Qt.alpha(roles[own.borderRole ?? "outline"] ?? api.theme.outline, own.borderOpacity ?? 1)
    readonly property int minLength: own.minimumLength ?? 0
    readonly property int maxLength: Math.min(slot?.maxLength ?? thickness, own.maximumLength ?? slot?.maxLength ?? thickness)
    readonly property string alignment: own.alignment ?? "center"
    readonly property var weightByName: ({thin: Font.Thin, light: Font.Light, regular: Font.Normal, medium: Font.Medium, semibold: Font.DemiBold, bold: Font.Bold, black: Font.Black})
    readonly property string baseFamily: barFont?.family ?? api.style.font.family
    readonly property var installedFonts: own.fontFamily || own.iconFontFamily ? Qt.fontFamilies() : []
    readonly property bool validFamily: familyInstalled(own.fontFamily)
    readonly property bool validIconFamily: familyInstalled(own.iconFontFamily)
    readonly property string family: validFamily ? own.fontFamily ?? baseFamily : baseFamily
    readonly property int baseSize: barFont?.pixelSize ?? api.style.font.body
    readonly property int pixelSize: Math.min(own.fontSize ?? baseSize, Math.max(1, thickness - crossPadding * 2)) // documented constant: two sides
    readonly property int weight: own.fontWeight ? weightByName[own.fontWeight] ?? Font.Normal : barFont?.weight ?? Font.Normal
    readonly property bool italic: own.fontItalic ?? barFont?.italic ?? false
    readonly property string iconFamily: validIconFamily ? own.iconFontFamily ?? family : family
    readonly property int iconSize: Math.min(own.iconSize ?? pixelSize, Math.max(1, thickness - crossPadding * 2)) // documented constant: two sides
    readonly property color requestedBackground: own.backgroundRole ? Qt.alpha(roles[own.backgroundRole], own.backgroundOpacity ?? 1) : slot?.backgroundColor ?? api.theme.surface
    readonly property color requestedText: roles[own.textRole ?? slot?.textRole ?? "onSurface"] ?? api.theme.onSurface
    readonly property color requestedIcon: roles[own.iconRole ?? own.textRole ?? slot?.textRole ?? "onSurface"] ?? api.theme.onSurface
    readonly property var pair: readablePair(requestedBackground, requestedText)
    readonly property bool hasBackground: !!own.backgroundRole || pair.backgroundFallback
    readonly property color background: pair.background
    readonly property color foreground: pair.foreground
    readonly property color iconColor: minimumContrast(requestedIcon, background) >= contrastThreshold ? requestedIcon : foreground
    readonly property real contrastThreshold: 4.5 // documented constant: WCAG AA
    property var reported: []
    readonly property var warnings: {
        const out = [];
        if (!validFamily) out.push("fontFamily: unavailable; using bar font");
        if (!validIconFamily) out.push("iconFontFamily: unavailable; using text font");
        if (own.fontSize !== null && own.fontSize !== undefined && pixelSize !== own.fontSize) out.push("fontSize: limited to bar thickness");
        if (own.iconSize !== null && own.iconSize !== undefined && iconSize !== own.iconSize) out.push("iconSize: limited to bar thickness");
        if (pair.textFallback) out.push("textRole: insufficient contrast; using readable theme role");
        if (pair.backgroundFallback) out.push("backgroundRole/backgroundOpacity: insufficient contrast; using opaque theme surface");
        if (own.iconRole && minimumContrast(requestedIcon, background) < contrastThreshold) out.push("iconRole: insufficient contrast; using text role");
        if (own.minimumLength !== null && own.minimumLength !== undefined && minLength > maxLength) out.push("minimumLength: limited to maximum available length");
        if (own.crossPadding !== crossPadding) out.push("crossPadding: limited to bar thickness");
        return out;
    }

    function familyInstalled(name) {
        if (!name || ["sans-serif", "serif", "monospace", "cursive", "fantasy"].includes(name.toLowerCase()))
            return true;
        return installedFonts.some(f => f.toLowerCase() === name.toLowerCase());
    }

    function linear(v) {
        return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); // documented constant: WCAG transfer function
    }

    function luminance(r, g, b) {
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b); // documented constant: WCAG luminance
    }

    function ratio(a, b) {
        return (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05); // documented constant: contrast ratio
    }

    function minimumContrast(fg, bg) {
        const fgL = luminance(fg.r, fg.g, fg.b);
        const darkL = luminance(bg.r * bg.a, bg.g * bg.a, bg.b * bg.a);
        const lightL = luminance(bg.r * bg.a + 1 - bg.a, bg.g * bg.a + 1 - bg.a, bg.b * bg.a + 1 - bg.a);
        if (fgL >= darkL && fgL <= lightL)
            return 1;
        return Math.min(ratio(fgL, darkL), ratio(fgL, lightL));
    }

    function readablePair(bg, fg) {
        if (minimumContrast(fg, bg) >= contrastThreshold)
            return {background: bg, foreground: fg, backgroundFallback: false, textFallback: false};
        if (minimumContrast(api.theme.onSurface, bg) >= contrastThreshold)
            return {background: bg, foreground: api.theme.onSurface, backgroundFallback: false, textFallback: true};
        if (minimumContrast(fg, api.theme.surface) >= contrastThreshold)
            return {background: api.theme.surface, foreground: fg, backgroundFallback: true, textFallback: false};
        return {background: api.theme.surface, foreground: api.theme.onSurface, backgroundFallback: true, textFallback: true};
    }

    function report() {
        for (const warning of warnings) {
            if (!reported.includes(warning))
                api.log.warn(warning);
        }
        reported = warnings;
    }
    onWarningsChanged: report()
    Component.onCompleted: report()
}
