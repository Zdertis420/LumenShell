import "../../modules/bar-cpu-load" as Indicator
import QtQuick
import QtTest

TestCase {
    id: test

    property var values: ({
        "label": "CPU",
        "refreshInterval": 2,
        "precision": 0,
        "unavailableBehavior": "show",
        "showIcon": false,
        "crossPadding": 0
    })
    property var currentReading: ({
        "state": "pending",
        "value": null
    })
    property int releases: 0
    property var fake: ({
        "id": "bar-cpu-load",
        "settings": {
            "values": test.values
        },
        "monitoring": {
            "subscribe": function(metric, selection, interval) {
                return handle;
            }
        },
        "log": {
            "warn": function() {
            }
        },
        "style": {
            "font": {
                "body": 13,
                "family": "sans-serif"
            },
            "spacing": {
                "xs": 4,
                "md": 12
            },
            "radius": {
                "sm": 4
            }
        },
        "theme": {
            "roles": {
                "onSurface": Qt.rgba(1, 1, 1, 1),
                "surface": Qt.rgba(0, 0, 0, 1),
                "outline": Qt.rgba(1, 1, 1, 1)
            },
            "onSurface": Qt.rgba(1, 1, 1, 1),
            "surface": Qt.rgba(0, 0, 0, 1),
            "outline": Qt.rgba(1, 1, 1, 1)
        }
    })

    function init() {
        releases = 0;
        values = {
            "label": "CPU",
            "refreshInterval": 2,
            "precision": 0,
            "unavailableBehavior": "show",
            "showIcon": false,
            "crossPadding": 0
        };
        currentReading = {
            "state": "pending",
            "value": null
        };
    }

    function test_formatsAndAppearance() {
        const indicator = createTemporaryObject(item, null);
        verify(indicator !== null);
        currentReading = {
            "state": "available",
            "unit": "bytes",
            "value": 2.14748e+09,
            "total": 4.29497e+09,
            "sourceLabel": "test mount"
        };
        compare(indicator.valueText, "2 GiB");
        values = Object.assign({
        }, values, {
            "capacityFormat": "percent",
            "showSource": true
        });
        compare(indicator.valueText, "50%");
        verify(indicator.presentation.includes("test mount"));
        values = Object.assign({
        }, values, {
            "capacityFormat": "available-total",
            "precision": 1
        });
        compare(indicator.valueText, "2.0 / 4.0 GiB");
        currentReading = {
            "state": "disabled",
            "value": null,
            "total": 0
        };
        compare(indicator.valueText, "Off");
        currentReading = {
            "state": "available",
            "unit": "celsius",
            "value": 0,
            "total": null
        };
        values = Object.assign({
        }, values, {
            "temperatureUnit": "fahrenheit",
            "precision": 0
        });
        compare(indicator.valueText, "32°F");
        currentReading = {
            "state": "available",
            "unit": "rpm",
            "value": 0,
            "total": null
        };
        compare(indicator.valueText, "0 RPM");
        currentReading = {
            "state": "available",
            "unit": "fan-percent",
            "value": 42,
            "total": null
        };
        compare(indicator.valueText, "42% target");
        indicator.slot = Object.assign({
        }, indicator.slot, {
            "vertical": true
        });
        compare(indicator.implicitWidth, 37);
        verify(indicator.presentation.includes("\n"));
        verify(!indicator.activeFocus);
        values = Object.assign({
        }, values, {
            "unavailableBehavior": "hide"
        });
        currentReading = {
            "state": "unavailable",
            "value": null
        };
        compare(indicator.implicitWidth, 0);
        compare(indicator.implicitHeight, 0);
        indicator.destroy();
    }

    function test_lookOverrides() {
        values = Object.assign({
        }, values, {
            "fontFamily": "Lumen Fixture Missing Font",
            "fontSize": 18,
            "fontWeight": "bold",
            "fontItalic": true,
            "textRole": "surface",
            "backgroundRole": "surface",
            "backgroundOpacity": 1,
            "padding": 5,
            "crossPadding": 2,
            "margin": 3,
            "gap": 6,
            "radius": 7,
            "borderWidth": 2,
            "borderRole": "outline",
            "borderOpacity": 0.5,
            "minimumLength": 20,
            "maximumLength": 100,
            "alignment": "end",
            "showIcon": true,
            "icon": "*",
            "iconFontFamily": "sans-serif",
            "iconSize": 15,
            "iconRole": "surface"
        });
        const look = createTemporaryObject(lookComponent, null);
        verify(look !== null);
        compare(look.family, "sans-serif");
        compare(look.pixelSize, 18);
        compare(look.weight, Font.Bold);
        verify(look.italic);
        compare(look.padding, 5);
        compare(look.crossPadding, 2);
        compare(look.margin, 3);
        compare(look.gap, 6);
        compare(look.radius, 7);
        compare(look.borderWidth, 2);
        compare(look.minLength, 20);
        compare(look.maxLength, 100);
        compare(look.alignment, "end");
        compare(look.iconSize, 15);
        verify(look.minimumContrast(look.foreground, look.background) >= 4.5);
        verify(look.minimumContrast(look.iconColor, look.background) >= 4.5);
    }

    function test_statesAndLifetime() {
        const indicator = createTemporaryObject(item, null);
        verify(indicator !== null);
        compare(indicator.valueText, "…");
        currentReading = {
            "state": "available",
            "unit": "percent",
            "value": 0,
            "total": null
        };
        compare(indicator.valueText, "0%");
        verify(indicator.implicitWidth > 16);
        currentReading = {
            "state": "unavailable",
            "value": null
        };
        compare(indicator.valueText, "N/A");
        indicator.destroy();
        tryCompare(test, "releases", 1);
    }

    name: "MonitoringItem"

    QtObject {
        id: handle

        readonly property var reading: test.currentReading

        function update(selection, interval) {
            return true;
        }

        function release() {
            test.releases++;
        }

    }

    Component {
        id: lookComponent

        Indicator.ItemLook {
            api: test.fake
            slot: ({
                "vertical": false,
                "thickness": 37,
                "maxLength": 300,
                "itemPadding": 8,
                "itemRadius": 4,
                "textRole": "onSurface",
                "backgroundColor": Qt.rgba(0, 0, 0, 1),
                "font": {
                    "family": "sans-serif",
                    "pixelSize": 13,
                    "weight": Font.Normal,
                    "italic": false
                }
            })
        }

    }

    Component {
        id: item

        Indicator.Item {
            api: test.fake
            slot: ({
                "vertical": false,
                "thickness": 37,
                "maxLength": 300,
                "itemPadding": 8,
                "itemRadius": 4,
                "textRole": "onSurface",
                "backgroundColor": Qt.rgba(0, 0, 0, 1),
                "font": {
                    "family": "sans-serif",
                    "pixelSize": 13,
                    "weight": Font.Normal,
                    "italic": false
                }
            })
            width: implicitWidth
            height: implicitHeight
        }

    }

}
