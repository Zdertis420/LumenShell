pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: row
    required property var entry
    required property CenterLook look
    required property real availableHeight
    property bool expanded: false
    signal clearRequested(double sequence)
    implicitHeight: content.implicitHeight + 2 * padding // documented constant: padding applies at both edges.
    readonly property int padding: Math.min(look.rowPadding, width / 4) // documented constant: reserve half the width for content.
    color: look.resolved.row.background
    radius: Math.min(look.rowRadius, Math.min(width, height) / 2) // documented constant: corner radius is bounded by half the smaller dimension.
    border.color: entry.urgency === "critical" ? look.resolved.critical : entry.read ? look.resolved.border : look.resolved.unread
    border.width: look.borderWidth

    ColumnLayout {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: row.padding
        spacing: row.look.rowGap

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: row.entry.source
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: row.look.resolved.mutedRow
                font.family: row.look.resolved.fonts.Source.family
                font.pixelSize: row.look.resolved.fonts.Source.pixelSize
                font.weight: row.look.resolved.fonts.Source.weight
                font.italic: row.look.resolved.fonts.Source.italic
            }
            Text {
                text: Qt.formatDateTime(new Date(row.entry.receivedAt), "hh:mm")
                color: row.look.resolved.mutedRow
                font.family: row.look.resolved.fonts.Timestamp.family
                font.pixelSize: row.look.resolved.fonts.Timestamp.pixelSize
                font.weight: row.look.resolved.fonts.Timestamp.weight
                font.italic: row.look.resolved.fonts.Timestamp.italic
            }
        }
        Text {
            Layout.fillWidth: true
            text: (row.entry.read ? "" : qsTr("Unread · ")) + (row.entry.urgency === "critical" ? qsTr("Critical · ") : "") + row.entry.summary
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            color: row.look.resolved.row.foreground
            font.family: row.look.resolved.fonts.Title.family
            font.pixelSize: row.look.resolved.fonts.Title.pixelSize
            font.weight: row.look.resolved.fonts.Title.weight
            font.italic: row.look.resolved.fonts.Title.italic
        }
        Text {
            Layout.fillWidth: true
            text: row.entry.body
            visible: text.length > 0
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: row.expanded ? 2147483647 : row.look.previewLines // documented constant: Qt's maximum line count for unrestricted text.
            elide: Text.ElideRight
            color: row.look.resolved.row.foreground
            font.family: row.look.resolved.fonts.Body.family
            font.pixelSize: row.look.resolved.fonts.Body.pixelSize
            font.weight: row.look.resolved.fonts.Body.weight
            font.italic: row.look.resolved.fonts.Body.italic
        }
        RowLayout {
            Text {
                text: (row.entry.urgency === "low" ? qsTr("Low") : row.entry.urgency === "critical" ? qsTr("Critical") : qsTr("Normal")) + " · " + (row.entry.active ? qsTr("Active") : row.entry.outcome === "expired" ? qsTr("Expired") : qsTr("Dismissed"))
                Layout.fillWidth: true
                elide: Text.ElideRight
                color: row.look.resolved.mutedRow
                font.family: row.look.resolved.fonts.Timestamp.family
                font.pixelSize: row.look.resolved.fonts.Timestamp.pixelSize
                font.weight: row.look.resolved.fonts.Timestamp.weight
                font.italic: row.look.resolved.fonts.Timestamp.italic
            }
            CenterControl {
                look: row.look
                panelHeight: row.availableHeight
                visible: row.entry.body.length > 0
                text: row.expanded ? qsTr("Collapse") : qsTr("Expand")
                onClicked: row.expanded = !row.expanded
            }
            CenterControl {
                look: row.look
                panelHeight: row.availableHeight
                text: qsTr("Remove")
                onClicked: row.clearRequested(row.entry.sequence)
            }
        }
    }
}
