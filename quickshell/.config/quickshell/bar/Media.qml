pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Mpris
import "../theme"
import "../services" as Services
import "../services/logic.js" as Logic

// Anchored immediately left of the status row. The player stays in place
// when pinned, and hovering controls never steals focus from the active app.
Card {
    id: root

    required property int availableWidth
    readonly property MprisPlayer player: Services.Media.player
    readonly property string title: player?.trackTitle || player?.identity || ""
    readonly property string artist: player?.trackArtist ?? ""
    readonly property string playIcon: player?.isPlaying ? "\u{f03e4}" : "\u{f040a}"

    compactWidth: compact.implicitWidth + 2 * Style.spaceMd
    expandedWidth: Math.max(120, Math.min(350, availableWidth))
    expandedHeight: details.implicitHeight
    // One reversible fade keeps the two sets of metadata mutually exclusive.
    property real reveal: view.open ? 1 : 0
    Behavior on reveal {
        NumberAnimation {
            duration: root.view.open ? Style.cardEnter : Style.cardExit
        }
    }
    pressed: press.active
    onVisibleChanged: {
        if (!visible)
            view.dismiss();
    }

    Item {
        anchors.fill: parent

        // Observe the entire press, even if the pointer leaves the card or
        // a transport control cancels its tap when the user drags away.
        PointHandler {
            id: press

            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        }

        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: root.view.toggle(true)
        }

        WheelSteps {
            onStep: direction => Logic.mediaAction(root.player, direction > 0 ? "previous" : "next")
        }

        Row {
            id: compact

            x: Style.spaceMd
            height: Style.barHeight
            spacing: Style.spaceMd
            opacity: Math.max(0, 1 - root.reveal * 2)

            Icon {
                id: symbol

                height: parent.height
                text: root.playIcon
                color: Theme.foreground
            }

            Label {
                height: parent.height
                // The compact label may give way to the clock even when the
                // expanded controls need a wider host.
                width: Math.max(0, Math.min(implicitWidth, Math.min(root.availableWidth, root.expandedWidth) - symbol.width - 3 * Style.spaceMd))
                visible: width > 0
                maximumLineCount: 1
                textFormat: Text.PlainText
                text: Logic.mediaLabel(root.title, root.artist, 28)
                elide: Text.ElideRight
            }
        }

        MediaPlayer {
            id: details

            anchors.right: parent.right
            width: root.expandedWidth
            player: root.player
            title: root.title
            artist: root.artist
            playIcon: root.playIcon
            enabled: root.view.open
            opacity: Math.max(0, root.reveal * 2 - 1)
        }

        // Keep this hit target separate from the transport buttons so their
        // taps cannot also toggle playback.
        Item {
            width: parent.width
            height: root.view.open ? details.summaryHeight : Style.barHeight

            HoverHandler {
                cursorShape: root.player?.canTogglePlaying ? Qt.PointingHandCursor : Qt.ArrowCursor
            }

            TapHandler {
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                onTapped: Logic.mediaAction(root.player, "toggle")
            }
        }
    }
}
