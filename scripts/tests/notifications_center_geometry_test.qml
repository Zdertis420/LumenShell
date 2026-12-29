import QtQuick
import QtTest
import "../../modules/notifications/CenterGeometry.js" as Geometry

TestCase {
    name: "NotificationCenterGeometry"
    readonly property var area: ({width: 1000, height: 800})
    readonly property var screen: ({width: 1200, height: 900})

    function place(anchor, edge, rect, offsetX = 0, offsetY = 0) {
        return Geometry.place(area, screen, anchor, edge, rect, 400, 300, 10, offsetX, offsetY);
    }

    function test_explicitAnchors() {
        const testCases = { "top-left": [10, 10], "top-center": [300, 10], "top-right": [590, 10],
                            "left-center": [10, 250], "right-center": [590, 250],
                            "bottom-left": [10, 490], "bottom-center": [300, 490], "bottom-right": [590, 490] };
        for (const [anchor, expected] of Object.entries(testCases)) {
            const result = place(anchor, "", null);
            compare(result.x, expected[0]);
            compare(result.y, expected[1]);
            compare(result.width, 400);
            compare(result.height, 300);
        }
    }

    function test_autoAndFallback() {
        const rect = {x: 500, y: 400, width: 200, height: 100};
        compare(place("auto", "top", rect).x, 300);
        compare(place("auto", "top", rect).y, 10);
        compare(place("auto", "bottom", rect).y, 490);
        compare(place("auto", "left", rect).x, 10);
        compare(place("auto", "left", rect).y, 250);
        compare(place("auto", "right", rect).x, 590);
        compare(place("auto", "", null).x, 590);
        compare(place("auto", "top", {x: 1190, y: 0, width: 10, height: 10}).x, 590);
    }

    function test_fitAndIndependentOffsets() {
        const result = place("top-left", "", null, -100, 25);
        compare(result.x, 10);
        compare(result.y, 35);
        verify(result.warnings.some(w => w.startsWith("centerOffsetX")));
        verify(!result.warnings.some(w => w.startsWith("centerOffsetY")));
        const tiny = Geometry.place({width: 20, height: 30}, screen, "bottom-right", "", null, 420, 520, 200, 0, 0);
        verify(tiny.width > 0 && tiny.height > 0);
        verify(tiny.x >= 0 && tiny.x + tiny.width <= 20);
        verify(tiny.y >= 0 && tiny.y + tiny.height <= 30);
    }

    function test_screenSelection() {
        const displays = [{name: "A"}, {name: "B"}, {name: "C"}];
        compare(Geometry.selectScreen(displays, "A", "B", "C", "C").name, "A");
        compare(Geometry.selectScreen(displays, "missing", "B", "C", "A").name, "C");
        compare(Geometry.selectScreen(displays, "", "B", "C", "A").name, "B");
        compare(Geometry.selectScreen(displays, "", "missing", "missing", "C").name, "C");
        compare(Geometry.selectScreen(displays, "", "", "", "").name, "A");
        compare(Geometry.selectScreen([], "", "", "", ""), null);
    }
}
