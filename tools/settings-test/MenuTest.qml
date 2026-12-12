// Test window for popup placement next to a top layer (the bar), shown by shell.qml.
// Each button opens a "menu" (an xdg_popup) next to itself.
//  - Green: opens above its button; the compositor MAY move it
//    (adjustment: All), the normal case.
//  - Red: opens on the chosen side; the compositor MUST NOT move it
//    (adjustment: None). Pick the side with the arrows first.
// Move the window up to the bar (ALT + drag), then click the buttons.
// A second click on a button closes its menu.
import Quickshell
import QtQuick

FloatingWindow {
    id: win
    title: "menu-test"
    implicitWidth: 640
    implicitHeight: 150
    color: "#e5e7eb"

    property int redSide: Edges.Top

    component MenuButton: Rectangle {
        id: btn
        property string label
        property int adjust
        property int side: Edges.Top
        property color menuColor
        width: 230; height: 70
        color: menuColor
        onSideChanged: menu.visible = false
        Text {
            anchors.centerIn: parent
            width: parent.width - 12
            text: btn.label
            color: "white"
            font.pixelSize: 15
            font.bold: true
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
        }
        MouseArea { anchors.fill: parent; onClicked: menu.visible = !menu.visible }

        PopupWindow {
            id: menu
            anchor.item: btn
            anchor.edges: btn.side
            anchor.gravity: btn.side
            anchor.adjustment: btn.adjust
            implicitWidth: 230
            implicitHeight: 160
            color: btn.menuColor
            Text {
                anchors.centerIn: parent
                text: "MENU\n(click the button\nagain to close)"
                color: "white"
                font.pixelSize: 15
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }

    component SideButton: Rectangle {
        id: sb
        property string arrow
        property int side
        width: 34; height: 34
        radius: 4
        color: win.redSide === side ? "#b91c1c" : "#9ca3af"
        Text { anchors.centerIn: parent; text: sb.arrow; color: "white"; font.pixelSize: 18; font.bold: true }
        MouseArea { anchors.fill: parent; onClicked: win.redSide = sb.side }
    }

    Row {
        anchors.centerIn: parent
        spacing: 16

        MenuButton {
            label: "Hyprland MAY move this menu (opens above)"
            adjust: PopupAdjustment.All
            side: Edges.Top
            menuColor: "#15803d"
        }

        MenuButton {
            label: "Hyprland must NOT move this menu"
            adjust: PopupAdjustment.None
            side: win.redSide
            menuColor: "#b91c1c"
        }

        // Side of the red menu: up, left, right, down.
        Grid {
            anchors.verticalCenter: parent.verticalCenter
            columns: 3
            spacing: 2
            Item { width: 34; height: 34 }
            SideButton { arrow: "↑"; side: Edges.Top }
            Item { width: 34; height: 34 }
            SideButton { arrow: "←"; side: Edges.Left }
            Item { width: 34; height: 34 }
            SideButton { arrow: "→"; side: Edges.Right }
            Item { width: 34; height: 34 }
            SideButton { arrow: "↓"; side: Edges.Bottom }
            Item { width: 34; height: 34 }
        }
    }
}
