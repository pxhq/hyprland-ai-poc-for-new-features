// Test app: a normal window with two buttons. Each opens a "menu" (an
// xdg_popup) that asks to open ABOVE its button.
//  - Left button: the compositor may slide/flip/resize the menu.
//  - Right button: the compositor may NOT move it (adjustment: None).
// Move the window up to the bar (ALT + drag), then click each button.
import Quickshell
import QtQuick

FloatingWindow {
    id: win
    title: "menu-test"
    implicitWidth: 420
    implicitHeight: 120
    color: "#e5e7eb"

    component MenuButton: Rectangle {
        id: btn
        property string label
        property int adjust
        property color menuColor
        width: 190; height: 50
        color: menuColor
        Text { anchors.centerIn: parent; text: btn.label; color: "white"; font.pixelSize: 13 }
        MouseArea { anchors.fill: parent; onClicked: menu.visible = !menu.visible }

        PopupWindow {
            id: menu
            anchor.item: btn
            anchor.edges: Edges.Top
            anchor.gravity: Edges.Top
            anchor.adjustment: btn.adjust
            implicitWidth: 190
            implicitHeight: 160
            color: btn.menuColor
            Text { anchors.centerIn: parent; text: "MENU\n(click button to close)"; color: "white"; horizontalAlignment: Text.AlignHCenter }
        }
    }

    Row {
        anchors.centerIn: parent
        spacing: 20
        MenuButton { label: "Menu: may move"; adjust: PopupAdjustment.All; menuColor: "#15803d" }
        MenuButton { label: "Menu: must not move"; adjust: PopupAdjustment.None; menuColor: "#b91c1c" }
    }
}
