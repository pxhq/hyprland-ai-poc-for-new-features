// Live settings for the POC, on the output Virtual-1 (mode 1280x800).
// Each change is sent at once with `hyprctl eval`, and lasts until Hyprland reloads its
// config ("Reset" does that).
//  - Insets: one box per edge. The app keeps the desktop at least 100 px wide and high.
//  - Colour of the margins: #rrggbb, or one of the swatches.
//  - Presets: the inset settings that were checked by script, and one that Hyprland
//    must refuse (no room left for the desktop).
//  - Test bars: more bars with the poc-bar namespace (so in_insets applies) on the bottom,
//    left and right edges. The demo bar stays on the top edge.
// The answer of Hyprland and the size of the desktop are shown at the bottom.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

FloatingWindow {
    id: win
    title: "settings-test"
    implicitWidth: 460
    implicitHeight: 640
    color: "#e5e7eb"

    readonly property int modeW: 1280
    readonly property int modeH: 800
    readonly property int minDesktop: 100
    property string sent: ""
    property string answer: ""
    property string desktop: "?"

    function luaMonitor(t, r, b, l) {
        return `hl.monitor({ output = "Virtual-1", mode = "1280x800", position = "0x0", scale = 1, `
             + `insets = { top = ${t}, right = ${r}, bottom = ${b}, left = ${l} }, insets_color = "${colorField.text}" })`;
    }

    function luaInsets() {
        return luaMonitor(insTop.value, insRight.value, insBottom.value, insLeft.value);
    }

    function setInsets(t, r, b, l) {
        // in this order, so that no box is above its limit on the way
        insTop.value = 0; insBottom.value = 0; insLeft.value = 0; insRight.value = 0;
        insTop.value = t; insBottom.value = b; insLeft.value = l; insRight.value = r;
        applyTimer.restart();
    }

    // A burst of clicks gives one command.
    Timer { id: applyTimer; interval: 150; onTriggered: send(["hyprctl", "eval", win.luaInsets()]) }

    function send(cmd) {
        win.sent = cmd.slice(1).join(" ");
        cmdProc.exec(cmd);
    }

    Process {
        id: cmdProc
        stdout: StdioCollector { onStreamFinished: win.answer = text.trim() }
        onExited: sizeProc.exec(["hyprctl", "-j", "monitors"])
    }

    Process {
        id: sizeProc
        stdout: StdioCollector {
            onStreamFinished: {
                const m = JSON.parse(text).find(o => o.name === "Virtual-1");
                win.desktop = m ? `${m.width} × ${m.height}` : "Virtual-1 not found";
            }
        }
    }

    Component.onCompleted: sizeProc.exec(["hyprctl", "-j", "monitors"])

    component Edge: SpinBox {
        from: 0
        stepSize: 10
        editable: true
        onValueModified: applyTimer.restart()
    }

    component Preset: Button {
        property var ins // [top, right, bottom, left]
        onClicked: win.setInsets(ins[0], ins[1], ins[2], ins[3])
    }

    component Swatch: Rectangle {
        property string hex
        width: 28; height: 28
        color: hex
        border.color: "#6b7280"
        MouseArea {
            anchors.fill: parent
            onClicked: { colorField.text = parent.hex; applyTimer.restart(); }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        Label { text: "Insets of Virtual-1 (mode 1280 × 800)"; font.bold: true }
        GridLayout {
            columns: 4
            Label { text: "Top" }
            Edge { id: insTop; value: 20; to: win.modeH - win.minDesktop - insBottom.value }
            Label { text: "Right" }
            Edge { id: insRight; value: 0; to: win.modeW - win.minDesktop - insLeft.value }
            Label { text: "Bottom" }
            Edge { id: insBottom; value: 30; to: win.modeH - win.minDesktop - insTop.value }
            Label { text: "Left" }
            Edge { id: insLeft; value: 50; to: win.modeW - win.minDesktop - insRight.value }
        }

        Label { text: "Colour of the margins"; font.bold: true }
        RowLayout {
            spacing: 6
            TextField {
                id: colorField
                text: "#000000"
                implicitWidth: 100
                validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
                onAccepted: applyTimer.restart()
            }
            Swatch { hex: "#000000" }
            Swatch { hex: "#374151" }
            Swatch { hex: "#ffffff" }
            Swatch { hex: "#dc2626" }
            Swatch { hex: "#7c3aed" }
        }

        Label { text: "Presets (checked by script)"; font.bold: true }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Preset { text: "Demo config"; ins: [20, 0, 30, 50] }
            Preset { text: "None"; ins: [0, 0, 0, 0] }
            Preset { text: "Top 20"; ins: [20, 0, 0, 0] }
            Preset { text: "Right 60"; ins: [0, 60, 0, 0] }
            Preset { text: "Bottom 30"; ins: [0, 0, 30, 0] }
            Preset { text: "Left 50"; ins: [0, 0, 0, 50] }
            Preset { text: "All 4 edges"; ins: [20, 10, 30, 50] }
        }
        Button {
            // sent as is: the boxes would not allow it
            text: "Too large: top 400 + bottom 400 (Hyprland must refuse it)"
            onClicked: win.send(["hyprctl", "eval", win.luaMonitor(400, 0, 400, 0)])
        }

        Label { text: "Test bars (namespace poc-bar)"; font.bold: true }
        RowLayout {
            CheckBox { id: bottomBar; text: "Bottom (asks for 60 px)" }
            CheckBox { id: leftBar; text: "Left" }
            CheckBox { id: rightBar; text: "Right" }
        }

        Button {
            text: "Reset (reload the config)"
            onClicked: {
                win.send(["hyprctl", "reload"]);
                insTop.value = 20; insRight.value = 0; insBottom.value = 30; insLeft.value = 50;
                colorField.text = "#000000";
            }
        }

        Item { Layout.fillHeight: true }

        Label { text: "Desktop: " + win.desktop; font.bold: true }
        Label { text: "Sent: " + win.sent; Layout.fillWidth: true; wrapMode: Text.WrapAnywhere; font.pixelSize: 11 }
        Label { text: "Answer: " + win.answer; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: 11 }
    }

    PanelWindow {
        visible: bottomBar.checked
        anchors { bottom: true; left: true; right: true }
        implicitHeight: 60
        WlrLayershell.namespace: "poc-bar"
        color: "#16a34a"
    }
    PanelWindow {
        visible: leftBar.checked
        anchors { left: true; top: true; bottom: true }
        implicitWidth: 12
        WlrLayershell.namespace: "poc-bar"
        color: "#2563eb"
    }
    PanelWindow {
        visible: rightBar.checked
        anchors { right: true; top: true; bottom: true }
        implicitWidth: 12
        WlrLayershell.namespace: "poc-bar"
        color: "#dc2626"
    }
}
