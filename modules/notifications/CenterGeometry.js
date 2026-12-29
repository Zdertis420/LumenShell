.pragma library

function clamp(value, minimum, maximum) {
    return Math.max(minimum, Math.min(maximum, value));
}

function selectScreen(screens, named, invoking, focused, primary, compositor = false) {
    const find = name => screens.find(screen => screen.name === name);
    return find(named) ?? (!named ? find(invoking) : null) ?? find(focused) ?? find(primary) ?? (compositor ? null : screens[0] ?? null);
}

function place(area, screen, anchor, edge, rect, requestedWidth, requestedHeight, requestedMargin, offsetX, offsetY) {
    const warnings = [];
    const availableWidth = Math.max(0, area.width);
    const availableHeight = Math.max(0, area.height);
    const margin = clamp(requestedMargin, 0, Math.max(0, Math.floor((Math.min(availableWidth, availableHeight) - 1) / 2)));
    const width = Math.min(requestedWidth, availableWidth - 2 * margin);
    const height = Math.min(requestedHeight, availableHeight - 2 * margin);
    if (margin !== requestedMargin) warnings.push("centerMargin: limited by usable area");
    if (width !== requestedWidth) warnings.push("centerWidth: limited by usable area");
    if (height !== requestedHeight) warnings.push("centerHeight: limited by usable area");
    const right = availableWidth - margin - width;
    const bottom = availableHeight - margin - height;
    const validAuto = anchor === "auto" && rect && screen?.width > 0 && screen?.height > 0 && Number.isFinite(rect.x) && Number.isFinite(rect.y) && rect.width > 0 && rect.height > 0 && ["top", "bottom", "left", "right"].includes(edge);
    if (anchor === "auto")
        anchor = validAuto ? edge + "-center" : "top-right";
    let x = anchor.includes("left") ? margin : anchor.includes("right") ? right : (availableWidth - width) / 2;
    let y = anchor.startsWith("top") ? margin : anchor.startsWith("bottom") ? bottom : (availableHeight - height) / 2;
    if (validAuto) {
        if (edge === "top" || edge === "bottom")
            x = (rect.x + rect.width / 2) / screen.width * availableWidth - width / 2;
        else
            y = (rect.y + rect.height / 2) / screen.height * availableHeight - height / 2;
    }
    x = clamp(x, margin, right);
    y = clamp(y, margin, bottom);
    if (x + offsetX >= 0 && x + offsetX + width <= availableWidth)
        x += offsetX;
    else
        warnings.push("centerOffsetX: offset outside usable area");
    if (y + offsetY >= 0 && y + offsetY + height <= availableHeight)
        y += offsetY;
    else
        warnings.push("centerOffsetY: offset outside usable area");
    return {x, y, width, height, warnings};
}
