// Test layers for the above_cursor layer rule, shown by shell.qml.
// Three overlay layers in the middle of the first screen, one per value of the rule:
//  - grey   (poc-cursor-0, no rule): the cursor is over it, as for any layer;
//  - orange (poc-cursor-1, above_cursor = 1): the cursor passes under it, clicks still reach it;
//  - blue   (poc-cursor-2, above_cursor = 2): the cursor cannot enter it.
// Each layer counts the clicks it receives. The rules are in config/hypr/hyprland.lua.
import Quickshell
import Quickshell.Wayland
import QtQuick

Scope {
    component ModeLayer: PanelWindow {
        id: layer
        property int mode
        property string label
        property int clicks: 0
        anchors { top: true; left: true }
        margins { top: 250; left: 120 + mode * 380 }
        implicitWidth: 220
        implicitHeight: 140
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "poc-cursor-" + mode
        color: ["#6b7280", "#ea580c", "#2563eb"][mode]

        Text {
            anchors.centerIn: parent
            horizontalAlignment: Text.AlignHCenter
            color: "white"
            font.pixelSize: 16
            text: layer.label + "\nclicks: " + layer.clicks
        }
        MouseArea {
            anchors.fill: parent
            onClicked: layer.clicks += 1
        }
    }

    ModeLayer { mode: 0; label: "0: cursor over" }
    ModeLayer { mode: 1; label: "1: cursor under" }
    ModeLayer { mode: 2; label: "2: cursor blocked" }
}
