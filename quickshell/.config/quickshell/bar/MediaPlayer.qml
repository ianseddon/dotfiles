pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Mpris
import Quickshell.Widgets
import "../theme"
import "../services/logic.js" as Logic

Item {
    id: root

    required property MprisPlayer player
    required property string title
    required property string artist
    required property string playIcon
    readonly property int padding: width < 180 ? 6 : width < 260 ? 10 : 14
    readonly property int art: width < 260 ? 53 : width < 330 ? 66 : 76
    readonly property bool hasProgress: Logic.mediaHasProgress(player)
    readonly property int summaryHeight: Math.max(cover.visible ? art : 0, metadata.implicitHeight) + 2 * padding
    readonly property int maxTextHeight: titleText.maximumLineCount * titleText.lineHeight + artistText.implicitHeight + progress.height + 2 * metadata.spacing
    readonly property int maxHeight: Math.max(art, maxTextHeight) + 2 * padding + transport.height

    implicitHeight: summaryHeight + transport.height

    function time(seconds: real): string {
        const total = Math.max(0, Math.floor(seconds));
        return `${Math.floor(total / 60)}:${String(total % 60).padStart(2, "0")}`;
    }

    // Position is sampled only while the controls are visible.
    Timer {
        interval: 1000
        running: root.enabled && root.hasProgress && root.player?.isPlaying
        repeat: true
        onTriggered: root.player?.positionChanged()
    }

    ClippingRectangle {
        id: cover

        x: root.padding
        y: (root.summaryHeight - height) / 2
        width: root.art
        height: width
        radius: Style.radiusSmall
        visible: root.width >= 220 && artImage.status === Image.Ready

        Image {
            id: artImage

            anchors.fill: parent
            source: root.player ? root.player.trackArtUrl : ""
            sourceSize: Qt.size(2 * root.art, 2 * root.art)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }

    Column {
        id: metadata

        x: root.padding + (cover.visible ? root.art + root.padding : 0)
        y: Math.round((root.summaryHeight - implicitHeight) / 2)
        width: parent.width - x - root.padding
        spacing: Style.spaceXs

        Label {
            id: titleText

            width: parent.width
            text: root.title
            textFormat: Text.PlainText
            font.pixelSize: 15
            font.weight: Font.DemiBold
            color: Theme.brightForeground
            maximumLineCount: 2
            wrapMode: Text.Wrap
            elide: Text.ElideRight
            lineHeightMode: Text.FixedHeight
            lineHeight: 20
        }

        Label {
            id: artistText

            width: parent.width
            maximumLineCount: 1
            visible: text.length > 0
            text: root.artist
            textFormat: Text.PlainText
            font.family: Theme.fontMono
            font.pixelSize: 12
            color: Theme.foreground
            elide: Text.ElideRight
        }

        Item {
            id: progress

            width: parent.width
            height: 28
            visible: root.hasProgress

            Rectangle {
                y: 6
                width: parent.width
                height: 3
                radius: 2
                color: Theme.muted

                Rectangle {
                    width: root.hasProgress ? parent.width * Math.min(1, root.player.position / root.player.length) : 0
                    height: parent.height
                    radius: parent.radius
                    color: Theme.accent
                }
            }

            Label {
                anchors.bottom: parent.bottom
                text: root.hasProgress ? root.time(root.player.position) : ""
                font.family: Theme.fontMono
                font.pixelSize: Style.fontSizeSmall
            }

            Label {
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                text: root.hasProgress ? root.time(root.player.length) : ""
                font.family: Theme.fontMono
                font.pixelSize: Style.fontSizeSmall
            }
        }
    }

    CardRule {
        x: root.padding
        y: root.summaryHeight
        width: parent.width - 2 * root.padding
        tickWidth: Style.spaceXl
    }

    Row {
        id: transport

        anchors.horizontalCenter: parent.horizontalCenter
        y: root.summaryHeight
        height: 52
        spacing: root.width < 180 ? 0 : Style.spaceMd

        Repeater {
            model: ["previous", "toggle", "next"]

            Icon {
                id: button

                required property string modelData
                readonly property bool toggle: modelData === "toggle"
                width: root.width < 180 ? 36 : 38
                height: transport.height
                text: toggle ? root.playIcon : modelData === "previous" ? "\u{f04ae}" : "\u{f04ad}"
                font.pixelSize: toggle ? 23 : 19
                enabled: Logic.mediaCan(root.player, modelData)
                opacity: enabled ? 1 : 0.4
                color: hover.hovered ? Theme.brightForeground : toggle ? Theme.accent : Theme.foreground

                HoverHandler {
                    id: hover

                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    onTapped: Logic.mediaAction(root.player, button.modelData)
                }
            }
        }
    }
}
