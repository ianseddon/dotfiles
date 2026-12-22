pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../theme"
import "../services"
import "../services/logic.js" as Logic

RowLayout {
    id: root

    required property CardState display
    readonly property bool hovered: pointer.hovered || scrolling.running
    readonly property bool pressed: tap.pressed

    spacing: Style.spaceSm
    Layout.leftMargin: -Style.spaceXs
    Layout.rightMargin: -Style.spaceXs
    Layout.preferredHeight: Style.barHeight

    HoverHandler {
        id: pointer
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        id: tap
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onTapped: (point, button) => {
            if (button === Qt.RightButton)
                Audio.toggleMute();
            else
                root.display.toggle(false);
        }
    }

    WheelSteps {
        onStep: direction => {
            if (Audio.ready) {
                Audio.setVolume(Logic.volumeStep(Audio.volume, direction));
                scrolling.restart();
            }
        }
    }

    Timer {
        id: scrolling
        interval: 1500
    }

    Connections {
        target: root.display
        function onSuppressedChanged() {
            if (root.display.suppressed)
                scrolling.stop();
        }
    }

    Icon {
        Layout.leftMargin: Style.spaceXs
        Layout.rightMargin: Style.spaceXs
        text: Logic.volumeIcon(Audio.volume, Audio.muted)
        color: Audio.muted ? Theme.red : pointer.hovered || root.display.open ? Theme.accent : Theme.darkForeground
    }

    Reveal {
        shown: Audio.muted
        Label {
            text: "muted"
            color: Theme.red
        }
    }
}
