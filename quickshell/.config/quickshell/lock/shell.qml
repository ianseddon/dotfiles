pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland
import "greeter"
import "greeter/theme"

ShellRoot {
    id: root

    readonly property var backgrounds: new Map()
    property int remaining: 0
    property string errorText: ""

    Component.onCompleted: {
        Quickshell.watchFiles = false;
        deadline.start();
        const screens = Quickshell.screens;
        remaining = screens.length;
        for (const screen of screens)
            snapshot.createObject(root, { output: screen });
    }

    // Bound the time spent waiting for screencopy, even on a sleeping output.
    Timer {
        id: deadline
        interval: 350
        onTriggered: lock.locked = true
    }

    Component {
        id: snapshot

        Process {
            id: capture
            required property ShellScreen output
            running: true
            command: ["timeout", "0.35", "bash", "-o", "pipefail", "-c",
                'grim -o "$1" -s 0.125 -t ppm - | magick -limit disk 0 ppm:- -blur 0x4 -strip png:- | base64 -w0',
                "lock-background", output.name]
            stdout: StdioCollector {
                onStreamFinished: {
                    if (!deadline.running)
                        return;
                    if (text)
                        root.backgrounds.set(capture.output, "data:image/png;base64," + text);
                    if (--root.remaining === 0) {
                        deadline.stop();
                        lock.locked = true;
                    }
                }
            }
        }
    }

    PamContext {
        id: pam

        // Authenticate the process owner using the existing screen-lock policy.
        config: "hyprlock"
        property string pending: ""

        function verify(password: string): void {
            if (!lock.secure || active || !password)
                return;
            root.errorText = "";
            pending = password;
            if (!start()) {
                pending = "";
                root.errorText = "Authentication unavailable";
            }
        }

        onPamMessage: {
            if (!responseRequired)
                return;
            if (responseVisible || !pending) {
                pending = "";
                abort();
                root.errorText = "Unexpected authentication prompt";
                return;
            }
            respond(pending);
            pending = "";
        }
        onCompleted: result => {
            pending = "";
            if (result === PamResult.Success && lock.secure) {
                console.info("Session unlock authenticated");
                lock.locked = false;
                Qt.quit();
            } else {
                root.errorText = result === PamResult.Error ? "Authentication unavailable" : "Try again";
            }
        }
    }

    WlSessionLock {
        id: lock

        WlSessionLockSurface {
            id: surface
            color: Theme.darkerBackground

            Image {
                anchors.fill: parent
                source: root.backgrounds.get(surface.screen) ?? ""
                cache: false
                opacity: 0.85
                fillMode: Image.PreserveAspectCrop
            }
            AuthView {
                anchors.fill: parent
                lockedSession: true
                username: Quickshell.env("USER")
                busy: pam.active
                errorText: root.errorText
                onSubmit: password => pam.verify(password)
                onDismissError: root.errorText = ""
            }
        }
    }
}
