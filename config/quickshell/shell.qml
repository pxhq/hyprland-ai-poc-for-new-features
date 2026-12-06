// POC: per-output black insets (feature 2) and a black top bar with a
// clock (feature 1), on every screen. They take pointer input and do
// nothing with it, so nothing under them can be reached.
import Quickshell
import Quickshell.Wayland
import QtQuick

Scope {
    // Insets in pixels, per output name. Outputs not listed get none.
    // Insets are now done by Hyprland itself (patched build): no strips here.
    readonly property var insets: ({})
    readonly property int barHeight: 20

    SystemClock { id: clock; precision: SystemClock.Minutes }

    // One black strip per screen edge, reserving its width (exclusive zone).
    component Inset: PanelWindow {
        property int size
        visible: size > 0
        color: "black"
        implicitWidth: size
        implicitHeight: size
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: perScreen
            required property var modelData
            readonly property var ins: insets[modelData.name] ?? { top: 0, bottom: 0, left: 0, right: 0 }

            Inset { screen: perScreen.modelData; size: perScreen.ins.top;    anchors { top: true;    left: true; right: true } }
            Inset { screen: perScreen.modelData; size: perScreen.ins.bottom; anchors { bottom: true; left: true; right: true } }
            Inset { screen: perScreen.modelData; size: perScreen.ins.left;   anchors { left: true;   top: true; bottom: true } }
            Inset { screen: perScreen.modelData; size: perScreen.ins.right;  anchors { right: true;  top: true; bottom: true } }

            PanelWindow {
                screen: perScreen.modelData
                anchors { top: true; left: true; right: true }
                implicitHeight: barHeight
                WlrLayershell.namespace: "poc-bar"
                color: "#7c3aed" // POC: purple, to tell the bar from the insets

                Text {
                    anchors.centerIn: parent
                    color: "white"
                    font.pixelSize: 13
                    text: Qt.formatDateTime(clock.date, "HH:mm")
                }
            }
        }
    }
}
