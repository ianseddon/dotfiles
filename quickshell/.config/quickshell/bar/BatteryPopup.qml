pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.UPower
import "../theme"
import "../services"
import "../services/logic.js" as Logic

// Battery details and power-profile selector.
Popup {
    id: root

    readonly property var profiles: [
        {
            id: PowerProfile.PowerSaver,
            label: "Power Saver"
        },
        {
            id: PowerProfile.Balanced,
            label: "Balanced"
        },
        ...(Battery.hasPerformanceProfile ? [
                {
                    id: PowerProfile.Performance,
                    label: "Performance"
                }
            ] : [])]

    readonly property string statusText: {
        const remaining = Logic.batteryDuration(Battery.timeRemaining);
        const watts = Battery.changeRate > 0.1 ? ` (${Battery.changeRate.toFixed(1)} W)` : "";
        if (Battery.full)
            return "Full";
        if (Battery.charging)
            return remaining ? `Charging · ${remaining} to full${watts}` : `Charging${watts}`;
        return remaining ? `${remaining} remaining${watts}` : `On battery${watts}`;
    }

    Column {
        spacing: Style.spaceMd

        Column {
            spacing: Style.spaceXs

            Row {
                spacing: Style.spaceSm

                Label {
                    text: "Battery"
                    color: Theme.brightForeground
                    font.weight: Font.DemiBold
                }

                Label {
                    text: `${Battery.percent}%   ${root.statusText}`
                    color: Theme.darkForeground
                }
            }

            Rectangle {
                width: 240
                height: 4
                radius: 2
                color: Theme.lighterBackground

                Rectangle {
                    width: parent.width * (Battery.percent / 100)
                    height: parent.height
                    radius: 2
                    color: Battery.level !== "normal" ? Theme.levelColour(Battery.level) : Battery.charging ? Theme.green : Theme.accent

                    Behavior on width {
                        NumberAnimation {
                            duration: Style.durationNormal
                        }
                    }
                }
            }

            Label {
                visible: Battery.healthSupported
                text: `Health ${Battery.healthPercent}%`
                color: Theme.darkForeground
                font.pixelSize: Style.fontSizeSmall
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.lighterBackground
        }

        Label {
            text: "Power Profile"
            color: Theme.darkForeground
            font.pixelSize: Style.fontSizeSmall
        }

        Repeater {
            model: root.profiles

            Row {
                id: profileRow

                required property var modelData
                readonly property bool current: modelData.id === Battery.profile

                spacing: Style.spaceSm

                Icon {
                    text: profileRow.current ? "\u{f043e}" : "\u{f043d}"
                    color: profileRow.current ? Theme.accent : Theme.darkForeground
                }

                Label {
                    text: profileRow.modelData.label
                    color: profileRow.current ? Theme.foreground : profileHover.hovered ? Theme.foreground : Theme.darkForeground
                }

                HoverHandler {
                    id: profileHover

                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    onTapped: Battery.setProfile(profileRow.modelData.id)
                }
            }
        }
    }
}
