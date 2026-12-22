pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Greetd
import "theme"

// Login screen on greetd, themed from /var/lib/greeter-theme/palette.json
// (THEME_PALETTE_PATH) and launching Hyprland through UWSM.
ShellRoot {
    id: root

    property string pendingPassword: ""
    property string errorText: ""
    property bool busy: false

    function submit(username: string, password: string): void {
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

            AuthView {
                anchors.fill: parent
                primary: surface.primary
                editableUser: true
                username: "ian"
                busy: root.busy
                errorText: root.errorText
                onSubmit: password => root.submit(username, password)
                onDismissError: root.errorText = ""
                onReboot: Quickshell.execDetached(["systemctl", "reboot"])
                onPowerOff: Quickshell.execDetached(["systemctl", "poweroff"])
            }
        }
    }
}
