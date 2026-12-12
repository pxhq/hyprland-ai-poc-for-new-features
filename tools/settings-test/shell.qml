// All the tests of the POC in one window, on the output Virtual-1 (mode 1280x800).
// Each test is shown or hidden with its box. "Quit", or closing the window, closes them all.
//  - Insets: one box per edge, sent at once with `hyprctl eval`. They last until Hyprland
//    reloads its config ("Reset" does that). The app keeps the desktop at least 100 px
//    wide and high.
//  - Colour of the margins: #rrggbb, or one of the swatches.
//  - Presets: the inset settings that were checked by script, and one that Hyprland must
//    refuse (no room left for the desktop).
//  - Bars: more bars with the poc-bar namespace (so in_insets applies) on the bottom, left
//    and right edges, and two small ones placed freely in the top margin, over the demo
//    bar: 200 px centred, and 150 px at the right, 40 px from the end, 10 px high.
//  - Tests: the three layers of CursorLayers.qml (above_cursor 0, 1 and 2), the layer with
//    a menu of LayerMenu.qml, the window of MenuTest.qml, and a test lock screen that
//    unlocks by itself after 20 s (no password).
// The demo config makes this window float at the top of the desktop (title poc-tests).
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

FloatingWindow {
    id: win
    title: "poc-tests"
    implicitWidth: 1200
    implicitHeight: 240
    color: "#e5e7eb"
    onVisibleChanged: if (!visible) Qt.quit()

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
        width: 26; height: 26
        color: hex
        border.color: "#6b7280"
        MouseArea {
            anchors.fill: parent
            onClicked: { colorField.text = parent.hex; applyTimer.restart(); }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 24

            ColumnLayout { // insets and their colour
                Layout.alignment: Qt.AlignTop
                spacing: 4
                Label { text: "Insets of Virtual-1 (1280 × 800)"; font.bold: true }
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
                        implicitWidth: 90
                        validator: RegularExpressionValidator { regularExpression: /#[0-9a-fA-F]{6}/ }
                        onAccepted: applyTimer.restart()
                    }
                    Swatch { hex: "#000000" }
                    Swatch { hex: "#374151" }
                    Swatch { hex: "#ffffff" }
                    Swatch { hex: "#dc2626" }
                    Swatch { hex: "#7c3aed" }
                }
            }

            ColumnLayout { // presets
                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: 300
                spacing: 4
                Label { text: "Presets (checked by script)"; font.bold: true }
                Flow {
                    Layout.fillWidth: true
                    spacing: 4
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
                    text: "Too large: Hyprland must refuse it"
                    onClicked: win.send(["hyprctl", "eval", win.luaMonitor(400, 0, 400, 0)])
                }
            }

            ColumnLayout { // test bars
                Layout.alignment: Qt.AlignTop
                spacing: 0
                Label { text: "Test bars (poc-bar)"; font.bold: true }
                CheckBox { id: bottomBar; text: "Bottom (asks for 60 px)" }
                CheckBox { id: leftBar; text: "Left" }
                CheckBox { id: rightBar; text: "Right" }
                CheckBox { id: centreBar; text: "Top, 200 px, centred" }
                CheckBox { id: endBar; text: "Top right, 150 px" }
            }

            ColumnLayout { // other tests
                Layout.alignment: Qt.AlignTop
                spacing: 0
                Label { text: "Tests"; font.bold: true }
                CheckBox { id: showCursorLayers; text: "Cursor: the 3 layers (0, 1, 2)" }
                CheckBox { id: showLayerMenu; text: "Layer 1 with a menu" }
                CheckBox { id: showMenuTest; text: "Menu test window" }
                RowLayout {
                    spacing: 6
                    Button { text: "Lock 20 s"; enabled: !lockLoader.active; onClicked: lockLoader.active = true }
                    Button {
                        text: "Reset"
                        onClicked: {
                            win.send(["hyprctl", "reload"]);
                            insTop.value = 20; insRight.value = 0; insBottom.value = 30; insLeft.value = 50;
                            colorField.text = "#000000";
                        }
                    }
                    Button { text: "Quit"; onClicked: Qt.quit() }
                }
            }
        }

        Label {
            Layout.fillWidth: true
            elide: Text.ElideRight
            font.pixelSize: 11
            text: "Desktop: " + win.desktop + "    Answer: " + win.answer
        }
        Label {
            Layout.fillWidth: true
            elide: Text.ElideRight
            font.pixelSize: 11
            text: "Sent: " + win.sent
        }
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
    PanelWindow {
        visible: centreBar.checked
        anchors { top: true }
        implicitWidth: 200; implicitHeight: 20
        WlrLayershell.namespace: "poc-bar"
        color: "#f59e0b"
    }
    PanelWindow {
        visible: endBar.checked
        anchors { top: true; right: true }
        margins.right: 40
        implicitWidth: 150; implicitHeight: 10
        WlrLayershell.namespace: "poc-bar"
        color: "#ec4899"
    }

    LazyLoader { active: showCursorLayers.checked; CursorLayers {} }
    LazyLoader { active: showLayerMenu.checked; LayerMenu {} }
    LazyLoader { active: showMenuTest.checked; MenuTest {} }

    // A new lock each time: it locks at once, unlocks by itself after 20 s, then is unloaded.
    LazyLoader {
        id: lockLoader
        Scope {
            id: lockScope
            property int remaining: 20
            WlSessionLock {
                id: lock
                locked: true
                WlSessionLockSurface {
                    color: "#3a0a0a"
                    Text {
                        anchors.centerIn: parent
                        horizontalAlignment: Text.AlignHCenter
                        color: "white"
                        font.pixelSize: 26
                        text: "Test lock screen\nIt unlocks by itself in " + lockScope.remaining + " s"
                    }
                }
            }
            Timer {
                interval: 1000; repeat: true; running: true
                onTriggered: {
                    lockScope.remaining -= 1;
                    if (lockScope.remaining <= 0) { lock.locked = false; stop(); unloadTimer.start(); }
                }
            }
            Timer { id: unloadTimer; interval: 1000; onTriggered: lockLoader.active = false }
        }
    }
}
