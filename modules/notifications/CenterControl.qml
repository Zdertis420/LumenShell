pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

ToolButton {
    id: control
    required property CenterLook look
    required property real panelHeight
    padding: Math.min(look.rowPadding, panelHeight / 20) // documented constant: retain space for the remaining controls on small screens.
    font.family: look.resolved.fonts.Control.family
    font.pixelSize: Math.min(look.resolved.fonts.Control.pixelSize, Math.max(look.style.font.caption, panelHeight / 10)) // documented constant: controls must fit on small screens.
    font.weight: look.resolved.fonts.Control.weight
    font.italic: look.resolved.fonts.Control.italic
    Accessible.name: text
    contentItem: Text {
        text: control.text
        font: control.font
        color: control.look.resolved.action.foreground
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    background: Rectangle {
        color: control.look.resolved.action.background
        radius: Math.min(control.look.rowRadius, height / 2) // documented constant: half the control height bounds its corner radius.
        border.color: control.look.resolved.border
        border.width: control.activeFocus ? control.look.borderWidth : 0
    }
}
