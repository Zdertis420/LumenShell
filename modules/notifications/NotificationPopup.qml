pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: popup

    required property Notice notice
    required property var settings
    required property var style
    required property var fonts
    required property color surfaceColor
    required property color textColor
    required property color timerColor
    required property color timerTrackColor
    required property color outlineColor
    required property bool selected
    readonly property int padding: Math.min(settings.padding ?? style.spacing.md, Math.floor(Math.min(width, height) / 4)) // documented constant: leave half the available dimension for contents.
    readonly property bool showTimer: notice.timeoutMs > 0 && settings.timerStyle !== "none"
    readonly property real innerHeight: Math.max(0, height - 2 * padding) // documented constant: two opposing padding edges.
    readonly property int timerGap: Math.min(settings.timerGap ?? style.spacing.xs, Math.floor(innerHeight / 4)) // documented constant: reserve space for popup content.

    color: surfaceColor
    radius: settings.radius ?? style.radius.lg
    border.color: outlineColor
    border.width: (settings.borderWidth ?? style.border.thin) + (selected ? style.border.thin : 0)
    clip: true

    RowLayout {
        id: contentRow

        anchors.fill: parent
        anchors.margins: popup.padding
        anchors.bottomMargin: popup.padding + (lineTimer.active ? lineTimer.height + popup.timerGap : 0)
        spacing: popup.style.spacing.sm

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: popup.style.spacing.xs

            Text {
                Layout.fillWidth: true
                text: popup.notice.notification?.appName || qsTr("Unknown application")
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: popup.textColor
                font.family: popup.fonts.source.family
                font.weight: popup.fonts.source.weight
                font.italic: popup.fonts.source.italic
                font.pointSize: popup.settings.sourceSize ?? popup.style.font.caption
            }

            Text {
                Layout.fillWidth: true
                text: popup.notice.notification?.summary ?? ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: popup.textColor
                font.family: popup.fonts.title.family
                font.italic: popup.fonts.title.italic
                font.pointSize: popup.settings.titleSize ?? popup.style.font.body
                font.weight: popup.fonts.title.weight
            }

            Text {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 0
                text: popup.notice.notification?.body ?? ""
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                color: popup.textColor
                font.family: popup.fonts.body.family
                font.weight: popup.fonts.body.weight
                font.italic: popup.fonts.body.italic
                font.pointSize: popup.settings.bodySize ?? popup.style.font.body
            }
        }

        ColumnLayout {
            Layout.alignment: Qt.AlignTop
            spacing: popup.timerGap

            ToolButton {
                id: dismissButton

                Layout.alignment: Qt.AlignRight
                Layout.maximumHeight: Math.max(1, contentRow.height)
                text: "×"
                Accessible.name: qsTr("Dismiss notification")
                focusPolicy: Qt.NoFocus
                font.family: popup.fonts.control.family
                font.weight: popup.fonts.control.weight
                font.italic: popup.fonts.control.italic
                font.pointSize: popup.settings.controlSize ?? popup.settings.titleSize ?? popup.style.font.body
                contentItem: Text {
                    text: dismissButton.text
                    color: popup.textColor
                    font: dismissButton.font
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    color: popup.surfaceColor
                    radius: popup.settings.radius ?? popup.style.radius.md
                    border.color: popup.outlineColor
                    border.width: dismissButton.hovered ? (popup.settings.borderWidth ?? popup.style.border.thin) : 0
                }
                onClicked: popup.notice.notification?.dismiss()
            }

            Loader {
                id: sideTimer

                Layout.alignment: Qt.AlignHCenter
                Layout.maximumWidth: Math.max(0, popup.width - popup.padding * 2 - popup.style.spacing.sm - popup.style.font.body) // documented constant: two opposing padding edges.
                Layout.maximumHeight: Math.max(0, contentRow.height - dismissButton.height - popup.timerGap)
                active: popup.showTimer && (popup.settings.timerStyle === "circle" || popup.settings.timerStyle === "text")
                visible: active && Layout.maximumHeight > 0
                sourceComponent: countdown
            }
        }
    }

    Loader {
        id: lineTimer

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: popup.padding
        active: popup.showTimer && popup.settings.timerStyle === "line"
        visible: active
        height: active ? Math.min(implicitHeight, popup.innerHeight / 4) : 0 // documented constant: reserve most of the popup height for the notice.
        sourceComponent: countdown
    }

    Component {
        id: countdown

        ExpiryIndicator {
            mode: popup.settings.timerStyle
            timeoutMs: popup.notice.timeoutMs
            remainingMs: popup.notice.remainingMs
            settings: popup.settings
            style: popup.style
            fontLook: popup.fonts.timer
            foreground: popup.timerColor
            trackColor: popup.timerTrackColor
        }
    }
}
