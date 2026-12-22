pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "theme"

FocusScope {
    id: scene

    property bool primary: true
    property bool lockedSession: false
    property bool editableUser: false
    property alias username: userInput.text
    property bool busy: false
    property string errorText: ""
    readonly property bool wide: width >= 900 && width > height

    signal submit(string password)
    signal dismissError()
    signal reboot()
    signal powerOff()

    focus: primary
    clip: true
    onBusyChanged: {
        passwordInput.clear();
        if (!busy && primary)
            passwordInput.forceActiveFocus();
    }

    Rectangle {
        anchors.fill: parent
        color: !scene.lockedSession ? Theme.darkerBackground
            : scene.wide ? "transparent" : Qt.alpha(Theme.darkerBackground, 0.78)
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    FileView {
        id: hostname
        path: "/etc/hostname"
    }

    component Label: Text {
        font.family: Theme.fontMono
        font.pixelSize: 14
        color: Qt.alpha(Theme.foreground, 0.75)
        textFormat: Text.PlainText
    }

    component Rule: Rectangle {
        required property color leftTick
        required property color rightTick
        height: 1
        color: Theme.lighterBackground

        Rectangle {
            width: 24
            height: 2
            color: parent.leftTick
        }
        Rectangle {
            anchors.right: parent.right
            width: 24
            height: 2
            color: parent.rightTick
        }
    }

    component PowerAction: Label {
        id: action
        signal triggered()
        required property color hoverColor
        anchors.verticalCenter: parent.verticalCenter
        color: hover.hovered ? hoverColor : Qt.alpha(Theme.foreground, 0.75)

        HoverHandler {
            id: hover
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
            onTapped: action.triggered()
        }
    }

    Image {
        visible: scene.wide && !scene.lockedSession
        x: -parent.width * 0.24
        width: parent.width
        height: parent.height
        clip: true
        // Evangelion Unit-01 via https://wallpaperset.com/w/full/9/b/7/172067.jpg
        source: visible ? "evangelion-unit-01.jpg" : ""
        fillMode: Image.PreserveAspectCrop
    }

    // Shade the clock separately so the skyline stays bright.
    Rectangle {
        anchors.fill: parent
        visible: scene.wide
        gradient: Gradient {
            GradientStop { position: 0.52; color: "transparent" }
            GradientStop { position: 1; color: "#ed000000" }
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: scene.wide
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.38; color: "transparent" }
            GradientStop { position: 0.72; color: Qt.alpha(Theme.darkerBackground, 0.9) }
            GradientStop { position: 0.755; color: Theme.darkerBackground }
        }
    }

    Item {
        visible: scene.primary && scene.wide
        anchors.left: parent.left
        anchors.leftMargin: parent.width * 0.04
        anchors.bottom: parent.bottom
        anchors.bottomMargin: parent.height * 0.06
        width: parent.width * 0.5
        height: dateLabel.height

        Text {
            anchors.bottom: dateLabel.top
            anchors.left: parent.left
            anchors.leftMargin: -font.pixelSize * 0.067
            text: Qt.formatTime(clock.date, "HH:mm")
            color: Theme.brightForeground
            font.family: "Noto Serif Display"
            font.bold: true
            font.pixelSize: Math.min(scene.width * 0.1, scene.height * 0.178)
        }
        Label {
            id: dateLabel
            text: Qt.formatDate(clock.date, "dddd  //  dd MMM yyyy").toUpperCase()
            color: Theme.foreground
            font.pixelSize: Math.max(14, Math.round(scene.height * 0.0195))
        }
    }

    Item {
        id: panel

        anchors.right: parent.right
        anchors.rightMargin: parent.width * 0.04
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width * (scene.wide ? 0.32 : 0.92)
        height: parent.height - 48
        visible: scene.primary

        Rule {
            anchors.top: parent.top
            anchors.topMargin: 30
            width: parent.width
            leftTick: Theme.accent
            rightTick: Theme.red
        }
        Label {
            text: "SYS // " + hostname.text().trim().toUpperCase()
            width: parent.width - status.width - 12
            elide: Text.ElideRight
        }
        Label {
            id: status
            anchors.right: parent.right
            text: scene.lockedSession ? "AUTH // LOCKED" : "AUTH // LOGIN"
            color: Theme.red
        }

        Column {
            anchors.centerIn: parent
            width: Math.min(parent.width, 380)
            spacing: 16

            Text {
                text: scene.wide ? (scene.lockedSession ? "画面ロック" : "個人認証") : Qt.formatTime(clock.date, "HH:mm")
                color: Theme.brightForeground
                font.family: scene.wide ? "Noto Serif CJK JP" : "Noto Serif Display"
                font.bold: true
                font.pixelSize: scene.wide ? Math.min(84, parent.width * (scene.lockedSession ? 0.2 : 0.22)) : Math.min(136, parent.width * 0.36)
            }
            Label {
                text: scene.wide ? (scene.lockedSession ? "SESSION LOCKED" : "USER AUTHENTICATION") : dateLabel.text
                color: Theme.accent
                font.pixelSize: scene.wide ? 18 : 16
            }
            Item {
                height: 32
            }

            Row {
                width: parent.width
                spacing: 10
                Label {
                    id: operatorLabel
                    text: "OP //"
                    color: userInput.activeFocus || userHover.hovered ? Theme.accent : Qt.alpha(Theme.foreground, 0.75)
                }
                TextInput {
                    id: userInput
                    width: parent.width - operatorLabel.width - parent.spacing
                    clip: true
                    color: Theme.foreground
                    selectionColor: Theme.selection
                    selectedTextColor: Theme.brightForeground
                    font.family: Theme.fontMono
                    font.pixelSize: 14
                    font.capitalization: activeFocus ? Font.MixedCase : Font.AllUppercase
                    enabled: !scene.busy && scene.editableUser
                    KeyNavigation.tab: passwordInput
                    Keys.onReturnPressed: passwordInput.forceActiveFocus()
                    Keys.onEnterPressed: passwordInput.forceActiveFocus()

                    HoverHandler {
                        id: userHover
                        cursorShape: Qt.IBeamCursor
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 48
                color: Theme.darkBackground
                border.color: scene.busy ? Theme.yellow : scene.errorText ? Theme.red : passwordInput.activeFocus ? Qt.alpha(Theme.accent, 0.6) : Theme.lighterBackground

                TextInput {
                    id: passwordInput
                    anchors.fill: parent
                    anchors.margins: 12
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    echoMode: TextInput.Password
                    passwordMaskDelay: 0
                    onActiveFocusChanged: {
                        if (scene.lockedSession && !activeFocus)
                            clear();
                    }
                    passwordCharacter: "▪"
                    color: Theme.brightForeground
                    selectionColor: Theme.selection
                    font.family: Theme.fontMono
                    font.pixelSize: 18
                    enabled: !scene.busy
                    visible: !scene.busy
                    focus: true
                    KeyNavigation.backtab: userInput
                    onAccepted: scene.submit(text)
                    Keys.onEscapePressed: {
                        clear();
                        scene.dismissError();
                    }

                }
                Label {
                    anchors.left: parent.left
                    anchors.leftMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    visible: scene.busy || passwordInput.text === ""
                    text: scene.busy ? "VERIFYING // ..." : "PASSCODE // _"
                    color: scene.busy ? Theme.yellow : Qt.alpha(Theme.foreground, 0.65)
                    font.italic: true
                }
                Label {
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !scene.busy && !passwordInput.text
                    text: "↵"
                    font.pixelSize: 20
                    color: Theme.accent
                }
                Label {
                    anchors.top: parent.bottom
                    anchors.topMargin: 12
                    width: parent.width
                    wrapMode: Text.Wrap
                    color: Theme.red
                    text: scene.errorText
                }
            }
        }

        Rule {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 30
            width: parent.width
            leftTick: Theme.muted
            rightTick: Theme.muted
        }

        Label {
            readonly property var battery: UPower.displayDevice
            anchors.bottom: parent.bottom
            visible: panel.width > 360
            text: battery.ready && battery.isLaptopBattery
                ? (UPower.onBattery ? "BAT" : "AC") + " // " + Math.round(battery.percentage * 100) + "%"
                : "SESSION // WAYLAND"
        }
        Row {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: 22
            visible: !scene.lockedSession
            PowerAction {
                text: "REBOOT"
                onTriggered: scene.reboot()
                hoverColor: Theme.yellow
            }
            PowerAction {
                text: "POWER OFF"
                onTriggered: scene.powerOff()
                hoverColor: Theme.red
            }
        }
    }
}
