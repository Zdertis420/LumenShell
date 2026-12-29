import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: backdrop
    signal closeRequested()
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "lumen-notification-backdrop"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    anchors { top: true; bottom: true; left: true; right: true }
    MouseArea {
        anchors.fill: parent
        onClicked: backdrop.closeRequested()
    }
}
