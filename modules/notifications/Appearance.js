.pragma library
.import "../prism/geometry.js" as ColorMath

// For translucent backgrounds consider the entire possible luminance interval.
// The endpoints describe the mathematical range of underlying pixel luminance.
function minimumContrast(text, background) {
    const dark = ColorMath.blend(background, {r: 0, g: 0, b: 0}, background.a);
    const light = ColorMath.blend(background, {r: 1, g: 1, b: 1}, background.a);
    const luminance = ColorMath.luminance(text);
    if (luminance >= ColorMath.luminance(dark) && luminance <= ColorMath.luminance(light))
        return 1;
    return Math.min(ColorMath.contrast(text, dark), ColorMath.contrast(text, light));
}

function pair(background, foreground, fallbackBackground, fallbackForeground) {
    if (minimumContrast(foreground, background) >= 4.5)
        return {background, foreground, backgroundFallback: false, textFallback: false};
    if (minimumContrast(fallbackForeground, background) >= 4.5)
        return {background, foreground: fallbackForeground, backgroundFallback: false, textFallback: true};
    if (minimumContrast(foreground, fallbackBackground) >= 4.5)
        return {background: fallbackBackground, foreground, backgroundFallback: true, textFallback: false};
    return {background: fallbackBackground, foreground: fallbackForeground, backgroundFallback: true, textFallback: true};
}
