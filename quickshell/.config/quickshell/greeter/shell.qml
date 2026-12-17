pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Greetd
import "../theme"

// Login screen on greetd, themed from /var/lib/greeter-theme/palette.json
// (THEME_PALETTE_PATH) and launching Hyprland through UWSM.
ShellRoot {
    id: root

    property string pendingPassword: ""
    property string errorText: ""
    property bool busy: false
    property string username: "ian"

    function submit(password: string): void {
        if (busy)
            return;
        const user = username.trim();
        if (!user) {
            errorText = "Enter a username.";
            return;
        }
        if (!Greetd.available) {
            errorText = "greetd socket unavailable (preview mode)";
            return;
        }
        busy = true;
        errorText = "";
        pendingPassword = password;
        if (Greetd.state === GreetdState.Inactive) {
            Greetd.createSession(user);
        } else if (Greetd.state === GreetdState.Authenticating) {
            const response = pendingPassword;
            pendingPassword = "";
            Greetd.respond(response);
        }
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Connections {
        target: Greetd

        function onAuthMessage(message: string, error: bool, responseRequired: bool, echoResponse: bool): void {
            if (error)
                root.errorText = message;
            if (responseRequired) {
                if (root.pendingPassword !== "") {
                    const response = root.pendingPassword;
                    root.pendingPassword = "";
                    Greetd.respond(response);
                } else {
                    root.busy = false;
                }
            } else {
                Greetd.respond("");
            }
        }

        function onReadyToLaunch(): void {
            Greetd.launch(["uwsm", "start", "-e", "-D", "Hyprland", "hyprland.desktop"], [], true);
        }

        function onAuthFailure(message: string): void {
            root.busy = false;
            root.pendingPassword = "";
            root.errorText = message || "Authentication failed";
        }

        function onError(error: string): void {
            root.busy = false;
            root.pendingPassword = "";
            root.errorText = error;
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: surface

            required property ShellScreen modelData
            readonly property bool primary: modelData === Quickshell.screens[0]

            screen: modelData
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: Theme.darkerBackground
            WlrLayershell.namespace: "quickshell:greeter"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: primary ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            ColumnLayout {
                anchors.centerIn: parent
                visible: surface.primary
                spacing: Style.spaceXl

                ColumnLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: Style.spaceXs

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Qt.formatTime(clock.date, "HH:mm")
                        color: Theme.brightForeground
                        font.family: Theme.fontSans
                        font.pixelSize: 56
                        font.weight: Font.Light
                        font.features: {
                            "tnum": 1
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Qt.formatDate(clock.date, "dddd, d MMMM yyyy")
                        color: Theme.darkForeground
                        font.family: Theme.fontSans
                        font.pixelSize: Style.fontSize
                    }
                }

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 320
                    implicitHeight: cardBody.implicitHeight + 2 * Style.spaceLg
                    color: Theme.background
                    radius: Style.radius
                    border.width: Style.border
                    border.color: Theme.lighterBackground

                    ColumnLayout {
                        id: cardBody

                        anchors.fill: parent
                        anchors.margins: Style.spaceLg
                        spacing: Style.spaceMd

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 38
                            radius: Style.radiusSmall
                            color: Theme.darkBackground
                            border.width: Style.border
                            border.color: userInput.activeFocus ? Theme.accent : Theme.lighterBackground

                            TextInput {
                                id: userInput

                                anchors.fill: parent
                                anchors.leftMargin: Style.spaceMd
                                anchors.rightMargin: Style.spaceMd
                                verticalAlignment: TextInput.AlignVCenter
                                text: root.username
                                onTextChanged: root.username = text
                                color: Theme.foreground
                                selectionColor: Theme.selection
                                selectedTextColor: Theme.brightForeground
                                font.family: Theme.fontSans
                                font.pixelSize: Style.fontSize
                                enabled: !root.busy
                                KeyNavigation.tab: passwordInput
                                Keys.onReturnPressed: passwordInput.forceActiveFocus()
                                Keys.onEnterPressed: passwordInput.forceActiveFocus()
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 38
                            radius: Style.radiusSmall
                            color: Theme.darkBackground
                            border.width: Style.border
                            border.color: passwordInput.activeFocus ? Theme.accent : Theme.lighterBackground

                            TextInput {
                                id: passwordInput

                                anchors.fill: parent
                                anchors.leftMargin: Style.spaceMd
                                anchors.rightMargin: Style.spaceMd
                                verticalAlignment: TextInput.AlignVCenter
                                echoMode: TextInput.Password
                                passwordCharacter: "•"
                                color: Theme.foreground
                                selectionColor: Theme.selection
                                selectedTextColor: Theme.brightForeground
                                font.family: Theme.fontSans
                                font.pixelSize: Style.fontSize
                                enabled: !root.busy
                                focus: true
                                KeyNavigation.backtab: userInput
                                Keys.onReturnPressed: root.submit(passwordInput.text)
                                Keys.onEnterPressed: root.submit(passwordInput.text)
                                Keys.onEscapePressed: {
                                    passwordInput.text = "";
                                    root.errorText = "";
                                }

                                Component.onCompleted: forceActiveFocus()

                                Connections {
                                    target: Greetd

                                    function onAuthFailure(): void {
                                        passwordInput.text = "";
                                        passwordInput.forceActiveFocus();
                                    }
                                }
                            }

                            Text {
                                anchors.fill: parent
                                anchors.leftMargin: Style.spaceMd
                                anchors.rightMargin: Style.spaceMd
                                verticalAlignment: Text.AlignVCenter
                                text: "Password"
                                color: Theme.muted
                                font.family: Theme.fontSans
                                font.pixelSize: Style.fontSize
                                visible: passwordInput.text === ""
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: root.errorText !== "" || root.busy
                            text: root.busy ? "Signing in..." : root.errorText
                            color: root.busy ? Theme.darkForeground : Theme.red
                            font.family: Theme.fontSans
                            font.pixelSize: Style.fontSizeSmall
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }

            Row {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: Style.spaceLg
                visible: surface.primary
                spacing: Style.spaceMd

                Text {
                    text: "Hyprland (uwsm)"
                    color: Theme.muted
                    font.family: Theme.fontSans
                    font.pixelSize: Style.fontSizeSmall
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: "\u{f0709}"
                    color: rebootHover.hovered ? Theme.yellow : Theme.darkForeground
                    font.family: Style.fontIcons
                    font.pixelSize: Style.iconSize
                    anchors.verticalCenter: parent.verticalCenter

                    HoverHandler {
                        id: rebootHover

                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        onTapped: Quickshell.execDetached(["systemctl", "reboot"])
                    }
                }

                Text {
                    text: "\u{f0425}"
                    color: powerHover.hovered ? Theme.red : Theme.darkForeground
                    font.family: Style.fontIcons
                    font.pixelSize: Style.iconSize
                    anchors.verticalCenter: parent.verticalCenter

                    HoverHandler {
                        id: powerHover

                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        onTapped: Quickshell.execDetached(["systemctl", "poweroff"])
                    }
                }
            }
        }
    }
}
