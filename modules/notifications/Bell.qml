pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import QtQuick.Layouts

Item {
    id: root
    required property var api
    required property var slot
    readonly property var shared: api.shared
    readonly property int unread: shared?.unreadCount ?? 0
    readonly property bool vertical: slot.vertical
    readonly property bool interactive: true
    readonly property bool showCount: look.available && unread > 0
    implicitWidth: vertical ? slot.thickness : Math.min(slot.maxLength, icon.implicitWidth + (showCount ? badge.implicitWidth + look.gap : 0) + 2 * look.padding) // documented constant: padding on both edges.
    implicitHeight: vertical ? Math.min(slot.maxLength, icon.implicitHeight + (showCount ? badge.implicitHeight + look.gap : 0) + 2 * look.padding) : slot.thickness // documented constant: padding on both edges.
    clip: true
    Accessible.role: Accessible.Button
    Accessible.name: !look.available ? qsTr("Notifications: service %1").arg(shared?.serviceState ?? "unknown") : qsTr("Notifications: %1 unread%2").arg(unread).arg(look.dnd ? qsTr(", do not disturb") : "")
    Accessible.onPressAction: shared?.toggleFromBell(slot)
    Keys.onReturnPressed: event => { if (slot.focused) { shared?.toggleFromBell(slot); event.accepted = true; } }
    Keys.onSpacePressed: event => { if (slot.focused) { shared?.toggleFromBell(slot); event.accepted = true; } }

    BellLook { id: look; api: root.api; slot: root.slot }

    Rectangle {
        anchors.fill: parent
        visible: look.hasBackground
        color: look.background
        radius: look.radius
    }

    GridLayout {
        anchors.centerIn: parent
        columns: root.vertical ? 1 : 2 // documented constant: icon and badge are the two cells of a horizontal bell.
        columnSpacing: look.gap
        rowSpacing: look.gap
        Item {
            id: icon
            implicitWidth: Math.min(look.size, root.slot.thickness)
            implicitHeight: implicitWidth
            Shape {
                visible: look.icon === ""
                anchors.fill: parent
                ShapePath {
                    strokeColor: look.foreground
                    strokeWidth: look.stroke
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    startX: icon.width * 0.18; startY: icon.height * 0.72 // documented constant: normalized bell outline start.
                    PathLine { x: icon.width * 0.29; y: icon.height * 0.60 } // documented constant: normalized left flare.
                    PathLine { x: icon.width * 0.29; y: icon.height * 0.38 } // documented constant: normalized left wall.
                    PathQuad { x: icon.width * 0.50; y: icon.height * 0.12; controlX: icon.width * 0.29; controlY: icon.height * 0.12 } // documented constant: left dome curve.
                    PathQuad { x: icon.width * 0.71; y: icon.height * 0.38; controlX: icon.width * 0.71; controlY: icon.height * 0.12 } // documented constant: right dome curve.
                    PathLine { x: icon.width * 0.71; y: icon.height * 0.60 } // documented constant: normalized right wall.
                    PathLine { x: icon.width * 0.82; y: icon.height * 0.72 } // documented constant: normalized right flare.
                    PathLine { x: icon.width * 0.18; y: icon.height * 0.72 } // documented constant: bell mouth.
                    PathMove { x: icon.width * 0.39; y: icon.height * 0.85 } // documented constant: clapper starting point.
                    PathQuad { x: icon.width * 0.61; y: icon.height * 0.85; controlX: icon.width * 0.50; controlY: icon.height } // documented constant: clapper curve.
                }
                ShapePath {
                    strokeColor: look.foreground
                    strokeWidth: look.dnd && look.available ? look.stroke : 0
                    fillColor: "transparent"
                    startX: icon.width * 0.12; startY: icon.height * 0.12 // documented constant: DND slash start.
                    PathLine { x: icon.width * 0.88; y: icon.height * 0.88 } // documented constant: DND slash end.
                }
            }
            Text {
                anchors.centerIn: parent
                visible: look.icon !== ""
                text: look.icon
                color: look.foreground
                font.family: look.iconFamily
                font.pixelSize: icon.width
            }
            Text {
                visible: !look.available && look.icon === ""
                anchors.right: parent.right
                anchors.top: parent.top
                text: root.shared?.serviceState === "unavailable" ? "!" : "?"
                color: look.foreground
                font.family: look.iconFamily
                font.pixelSize: Math.max(1, Math.round(icon.width * 0.6)) // documented constant: status mark occupies the upper corner of the icon.
                font.bold: true
            }
        }
        Rectangle {
            id: badge
            visible: root.showCount
            implicitWidth: Math.min(root.slot.thickness, count.implicitWidth + 2 * look.badgePadding) // documented constant: padding on both edges.
            implicitHeight: Math.min(root.slot.thickness, count.implicitHeight + 2 * look.badgePadding) // documented constant: padding on both edges.
            color: look.badgeBackground
            radius: look.badgeRadius
            Text {
                id: count
                anchors.centerIn: parent
                width: Math.max(1, badge.width - 2 * look.badgePadding) // documented constant: padding on both edges.
                height: Math.max(1, badge.height - 2 * look.badgePadding) // documented constant: padding on both edges.
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                fontSizeMode: Text.Fit
                minimumPixelSize: 1
                text: root.unread
                color: look.badgeForeground
                font.family: look.badgeFamily
                font.pixelSize: look.badgeSize
                font.weight: look.badgeWeight
                font.italic: look.badgeItalic
            }
        }
    }
    MouseArea { anchors.fill: parent; onClicked: root.shared?.toggleFromBell(root.slot) }
}
