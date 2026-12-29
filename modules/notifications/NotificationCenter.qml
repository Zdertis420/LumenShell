pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "CenterGeometry.js" as Geometry

PanelWindow {
    id: win
    required property var api
    required property HistoryStore store
    required property string serviceState
    property var wantedScreen
    property string invokingEdge: ""
    property var invokingRect: null
    property var initialScrollAnchor: null
    signal scrollAnchorChanged(var anchor)
    signal closeRequested()
    signal clearRequested(double sequence)
    signal clearAllRequested()
    signal dndRequested()
    property bool doNotDisturb: false
    property bool dndPending: false
    property bool dndFailed: false
    readonly property var settings: api.settings.values
    readonly property var style: api.style
    readonly property var geometry: Geometry.place({width: width, height: height}, screen, settings.centerAnchor, invokingEdge, invokingRect, settings.centerWidth, settings.centerHeight, look.margin, settings.centerOffsetX, settings.centerOffsetY)
    property var geometryWarnings: []
    function reportFitWarnings(): void {
        if (!width || !height)
            return;
        for (const warning of geometry.warnings) {
            if (!geometryWarnings.includes(warning))
                api.log.warn(warning);
        }
        geometryWarnings = geometry.warnings;
    }
    onGeometryChanged: reportFitWarnings()

    CenterLook { id: look; api: win.api }
    readonly property alias centerLook: look

    screen: wantedScreen
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "lumen-notification-center"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    mask: Region { item: panel }

    Rectangle {
        id: panel
        width: win.geometry.width
        height: win.geometry.height
        x: win.geometry.x
        y: win.geometry.y
        radius: Math.min(look.radius, Math.min(width, height) / 2) // documented constant: maximum corner radius is half the smaller dimension.
        color: look.resolved.surface.background
        border.color: look.resolved.border
        border.width: look.borderWidth
        clip: true
        focus: true
        Keys.onEscapePressed: win.closeRequested()

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Math.min(look.padding, Math.floor(Math.min(panel.width, panel.height) / 4)) // documented constant: reserve half the smaller dimension for content.
            spacing: Math.min(look.gap, panel.height / 12) // documented constant: keep header and actions within fit height.

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: qsTr("Notifications")
                    color: look.resolved.surface.foreground
                    font.family: look.resolved.fonts.Heading.family
                    font.pixelSize: Math.min(look.resolved.fonts.Heading.pixelSize, Math.max(win.style.font.caption, panel.height / 8)) // documented constant: constrain heading on small displays.
                    font.weight: look.resolved.fonts.Heading.weight
                    font.italic: look.resolved.fonts.Heading.italic
                    elide: Text.ElideRight
                }
                CenterControl {
                    look: win.centerLook
                    panelHeight: panel.height
                    text: qsTr("Clear all")
                    enabled: win.store.entries.count > 0
                    onClicked: win.clearAllRequested()
                }
                CenterControl {
                    look: win.centerLook
                    panelHeight: panel.height
                    text: qsTr("Close")
                    onClicked: win.closeRequested()
                }
            }
            Text {
                Layout.fillWidth: true
                visible: win.dndFailed
                text: qsTr("Could not save do not disturb preference")
                color: look.resolved.surface.foreground
                font.family: look.resolved.fonts.Control.family
                font.pixelSize: look.resolved.fonts.Control.pixelSize
                wrapMode: Text.Wrap
            }
            CenterControl {
                look: win.centerLook
                panelHeight: panel.height
                Layout.fillWidth: true
                text: win.doNotDisturb ? qsTr("Do not disturb: On") : qsTr("Do not disturb: Off")
                enabled: !win.dndPending
                onClicked: win.dndRequested()
            }
            Text {
                Layout.fillWidth: true
                visible: win.serviceState !== "available"
                text: win.serviceState === "unavailable" ? qsTr("Notification service unavailable") : qsTr("Notification service status unknown")
                color: look.resolved.mutedSurface
                font.family: look.resolved.fonts.Source.family
                font.pixelSize: look.resolved.fonts.Source.pixelSize
                font.weight: look.resolved.fonts.Source.weight
                font.italic: look.resolved.fonts.Source.italic
                wrapMode: Text.Wrap
            }
            Text {
                visible: win.store.entries.count === 0
                Layout.alignment: Qt.AlignHCenter
                text: qsTr("No notifications")
                color: look.resolved.mutedSurface
                font.family: look.resolved.fonts.Body.family
                font.pixelSize: look.resolved.fonts.Body.pixelSize
                font.weight: look.resolved.fonts.Body.weight
                font.italic: look.resolved.fonts.Body.italic
            }
            ListView {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                model: win.store.entries
                clip: true
                spacing: look.rowGap
                property bool anchorReady: false
                function saveAnchor(): void {
                    if (count === 0)
                        return;
                    const index = indexAt(1, contentY + 1);
                    const item = index >= 0 ? itemAtIndex(index) : null;
                    if (item)
                        win.scrollAnchorChanged({sequence: win.store.entries.get(index).sequence, offset: Math.max(0, contentY - item.y)});
                }
                onContentYChanged: {
                    if (anchorReady)
                        saveAnchor();
                }
                Component.onCompleted: {
                    const anchor = win.initialScrollAnchor;
                    if (anchor) {
                        Qt.callLater(() => {
                            const index = win.store.indexOf(anchor.sequence);
                            if (index >= 0) {
                                list.positionViewAtIndex(index, ListView.Beginning);
                                list.contentY += anchor.offset;
                            }
                            list.anchorReady = true;
                        });
                    } else
                        anchorReady = true;
                }
                delegate: HistoryRow {
                    required property var model
                    width: list.width
                    look: win.centerLook
                    availableHeight: panel.height
                    entry: model
                    onClearRequested: sequence => win.clearRequested(sequence)
                }
                ScrollBar.vertical: ScrollBar {
                    contentItem: Rectangle { color: look.resolved.border; radius: look.rowRadius; implicitWidth: look.style.spacing.xs }
                }
            }
        }
    }
}
