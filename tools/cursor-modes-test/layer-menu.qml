import QtQuick
import Quickshell
import Quickshell.Wayland

// A layer with above_cursor = 1 (namespace poc-cursor-1, see the demo config) and a menu
// (an xdg popup) that it keeps open. The cursor should be seen over the menu.
ShellRoot {
    PanelWindow {
        id: panel
        anchors { top: true; left: true }
        margins { top: 450; left: 500 }
        implicitWidth: 220; implicitHeight: 60
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "poc-cursor-1"
        color: "#ea580c"
        Text { anchors.centerIn: parent; text: "mode 1 + menu"; color: "white" }
        PopupWindow {
            anchor.window: panel
            anchor.rect.x: 0
            anchor.rect.y: panel.height
            implicitWidth: 220; implicitHeight: 120
            visible: true
            color: "#16a34a"
            Text { anchors.centerIn: parent; text: "menu of the layer"; color: "white" }
        }
    }
}
