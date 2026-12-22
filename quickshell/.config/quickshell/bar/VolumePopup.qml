pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../theme"
import "../services"
import "../services/logic.js" as Logic

StatusPanel {
    id: root

    readonly property int rowHeight: 28
    readonly property var names: Logic.outputLabels(Audio.sinks)
    readonly property bool dragging: drag.pressed
    signal dismiss

    title: "Volume"
    maxRowsHeight: level.height + 2 * Style.border + output.height + 4 * rowHeight + mixer.height

    Item {
        id: level

        width: parent.width
        height: 56
        enabled: root.open && Audio.ready

        Icon {
            id: mute

            anchors.verticalCenter: parent.verticalCenter
            width: 26
            height: 34
            font.pixelSize: 20
            text: Logic.volumeIcon(Audio.volume, Audio.muted)
            color: Audio.muted ? Theme.red : muteHover.hovered ? Theme.accent : Theme.foreground

            HoverHandler {
                id: muteHover
                cursorShape: Qt.PointingHandCursor
            }
            TapHandler {
                onTapped: Audio.toggleMute()
            }
        }

        Item {
            id: rail

            anchors.left: mute.right
            anchors.leftMargin: 10
            anchors.right: percent.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            height: 40

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3

                Repeater {
                    model: 20

                    Rectangle {
                        id: cell

                        required property int index
                        width: (rail.width - 19 * 3) / 20
                        height: 24
                        radius: 2
                        color: Theme.muted

                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(1, Audio.volume * 20 - cell.index))
                            height: parent.height
                            radius: 2
                            color: Audio.muted ? Qt.alpha(Theme.foreground, 0.5) : Theme.accent
                        }
                    }
                }
            }

            MouseArea {
                id: drag

                property var sink
                anchors.fill: parent
                preventStealing: true
                cursorShape: Qt.PointingHandCursor

                function adjust(x: real): void {
                    if (sink && sink === Audio.sink && root.open)
                        Audio.setVolume(x / width);
                }

                onPressed: mouse => {
                    sink = Audio.sink;
                    adjust(mouse.x);
                }
                onPositionChanged: mouse => {
                    if (pressed)
                        adjust(mouse.x);
                }
                onReleased: sink = null
                onCanceled: sink = null

                Connections {
                    target: Audio
                    function onSinkChanged() {
                        drag.sink = null;
                    }
                }
            }

            WheelSteps {
                onStep: direction => Audio.setVolume(Logic.volumeStep(Audio.volume, direction))
            }
        }

        Label {
            id: percent

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 46
            horizontalAlignment: Text.AlignRight
            text: Audio.ready ? `${Math.round(Audio.volume * 100)}%` : "—"
            color: Theme.brightForeground
            font.family: Theme.fontMono
            font.pixelSize: 16
            font.weight: Font.Medium
        }
    }

    Divider {}

    Label {
        id: output

        width: parent.width
        height: 28
        text: devices.count ? "Output" : "No outputs available"
        color: Qt.alpha(Theme.foreground, 0.8)
        font.family: Theme.fontMono
        font.pixelSize: Style.fontSizeSmall
    }

    ListView {
        id: devices

        width: parent.width
        height: Math.min(4, count) * root.rowHeight
        clip: true
        enabled: root.open
        boundsBehavior: Flickable.StopAtBounds
        model: Audio.sinks
        currentIndex: Audio.sinks.indexOf(Audio.sink)
        delegate: Item {
            id: device

            required property int index
            required property var modelData
            readonly property bool current: modelData === Audio.sink
            width: devices.width
            height: root.rowHeight

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                text: device.current ? "\u{f043e}" : "\u{f043d}"
                color: device.current ? Theme.accent : Qt.alpha(Theme.foreground, 0.7)
            }
            Label {
                x: 28
                width: parent.width - x
                height: parent.height
                text: root.names[device.index] ?? ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: device.current || sinkHover.hovered ? Theme.lightForeground : Qt.alpha(Theme.foreground, 0.88)
            }

            HoverHandler {
                id: sinkHover
                cursorShape: Qt.PointingHandCursor
            }
            TapHandler {
                onTapped: {
                    if (device.modelData && Audio.sinks.includes(device.modelData))
                        Audio.useSink(device.modelData);
                }
            }

            readonly property bool showTip: root.open && sinkHover.hovered && !devices.moving
            onShowTipChanged: {
                if (!showTip)
                    tip.open = false;
            }
            Timer {
                running: device.showTip
                interval: 650
                onTriggered: tip.open = true
            }
            Popup {
                id: tip

                owner: device
                interactive: false
                padding: Style.spaceSm
                Label {
                    text: Logic.outputName(device.modelData)
                    textFormat: Text.PlainText
                    font.pixelSize: Style.fontSizeSmall
                    width: Math.min(implicitWidth, 310)
                    wrapMode: Text.Wrap
                }
            }
        }
    }

    Divider {}

    Item {
        id: mixer

        width: parent.width
        height: 41
        enabled: root.open
        Label {
            height: parent.height
            text: "Open mixer"
            color: mixerHover.hovered ? Theme.accent : Theme.foreground
            font.pixelSize: 12
        }
        Icon {
            anchors.right: parent.right
            height: parent.height
            text: "\u{f03cc}"
            color: Theme.accent
        }
        HoverHandler {
            id: mixerHover
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
            onTapped: {
                Quickshell.execDetached(["pavucontrol"]);
                root.dismiss();
            }
        }
    }

    component Divider: Rectangle {
        width: parent.width
        height: Style.border
        color: Theme.lighterBackground
    }
}
