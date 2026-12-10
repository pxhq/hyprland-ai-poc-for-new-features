// POC: a purple top bar with a clock, on every screen. The black margins
// (insets) are drawn by the patched Hyprland, not here. The bar takes pointer
// input and does nothing with it, so nothing under it can be reached.
import Quickshell
import Quickshell.Wayland
import QtQuick

Scope {
    readonly property int barHeight: 20

    SystemClock { id: clock; precision: SystemClock.Minutes }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; left: true; right: true }
            implicitHeight: barHeight
            WlrLayershell.namespace: "poc-bar"
            color: "#7c3aed" // purple, to tell the bar from the black margins

            Text {
                anchors.centerIn: parent
                color: "white"
                font.pixelSize: 13
                text: Qt.formatDateTime(clock.date, "HH:mm")
            }
        }
    }
}
