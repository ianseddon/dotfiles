pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.UPower
import "../theme"
import "../services"
import "../services/logic.js" as Logic

StatusPanel {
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

    readonly property int rowHeight: 28
    readonly property bool pressed: press.active
    readonly property color tint: Battery.level !== "normal" ? Theme.levelColour(Battery.level) : Battery.charging ? Theme.green : Theme.accent

    title: "Battery"
    caption: Battery.healthSupported ? `Health ${Battery.healthPercent}%` : ""
    maxRowsHeight: reading.height + heading.height + 3 * rowHeight + bottomPadding.height

    PointHandler {
        id: press
        acceptedButtons: Qt.LeftButton
    }

    Item {
        id: reading

        width: parent.width
        height: 79

        Rectangle {
            id: pack

            anchors.verticalCenter: parent.verticalCenter
            width: 104
            height: 38
            radius: Style.radiusSmall
            border.width: 2
            border.color: Qt.alpha(Theme.foreground, 0.68)
            color: "transparent"

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: parent.width + 2
                width: 4
                height: 14
                radius: 2
                color: pack.border.color
            }
            Row {
                anchors.centerIn: parent
                spacing: 3
                Repeater {
                    model: 10
                    Rectangle {
                        id: cell

                        required property int index
                        height: pack.height - Style.spaceMd
                        width: (pack.width - Style.spaceMd - 9 * 3) / 10
                        radius: 1.5
                        color: Theme.muted

                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(1, Battery.percent / 10 - cell.index))
                            height: parent.height
                            radius: parent.radius
                            color: root.tint
                        }
                    }
                }
            }
        }

        Column {
            x: pack.width + Style.spaceXl
            width: parent.width - x
            anchors.verticalCenter: parent.verticalCenter

            Item {
                width: parent.width
                height: 30
                Label {
                    id: percent

                    height: parent.height
                    text: `${Battery.percent}%`
                    color: Battery.level !== "normal" ? root.tint : Theme.brightForeground
                    font.family: Theme.fontMono
                    font.weight: Font.DemiBold
                    font.pixelSize: 24
                }
                Label {
                    anchors.right: parent.right
                    anchors.baseline: percent.baseline
                    text: Logic.batteryRate(Battery.charging || Battery.discharging, Battery.changeRate)
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                    opacity: 0.88
                }
            }
            Label {
                width: parent.width
                height: 20
                text: Logic.batteryStatus(Battery)
                textFormat: Text.PlainText
                font.pixelSize: 12
                elide: Text.ElideRight
            }
        }
    }

    Item {
        id: heading

        width: parent.width
        height: 30
        Rectangle {
            width: parent.width
            height: Style.border
            color: Theme.muted
        }
        Label {
            y: 10
            text: "Power profile"
            font.family: Theme.fontMono
            font.pixelSize: Style.fontSizeSmall
            opacity: 0.85
        }
    }

    Repeater {
        model: root.profiles

        Item {
            id: row

            required property var modelData
            readonly property bool current: modelData.id === Battery.profile
            width: parent.width
            height: root.rowHeight
            enabled: root.open && Battery.present

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                text: row.current ? "\u{f043e}" : "\u{f043d}"
                color: row.current ? Theme.accent : Qt.alpha(Theme.foreground, 0.7)
            }
            Label {
                x: 28
                height: parent.height
                text: row.modelData.label
                color: row.current || pointer.hovered ? Theme.lightForeground : Qt.alpha(Theme.foreground, 0.88)
            }

            HoverHandler {
                id: pointer
                cursorShape: Qt.PointingHandCursor
            }
            TapHandler {
                onTapped: Battery.setProfile(row.modelData.id)
            }
        }
    }

    Item {
        id: bottomPadding
        width: parent.width
        height: Style.spaceXs
    }
}
