pragma ComponentBehavior: Bound

import QtQuick
import "../theme"

// The host supplies placement and the compositor grab. All animated
// geometry and pointer interaction live on the visible surface itself.
Rectangle {
    id: root

    readonly property alias view: display
    required property real compactWidth
    required property real expandedWidth
    required property real expandedHeight
    property bool pressed: false
    signal keyPressed(var event)

    width: display.open ? expandedWidth : compactWidth
    height: display.open ? expandedHeight : Style.barHeight
    radius: display.open ? 7 : Style.barHeight / 2
    color: display.open ? Qt.alpha(Theme.darkerBackground, 0.97) : Qt.alpha(Theme.background, Style.pillOpacity)
    border.width: Style.border
    border.color: Theme.lighterBackground
    clip: true
    focus: display.pinned
    Keys.enabled: display.pinned
    Keys.onEscapePressed: display.dismiss()
    Keys.onPressed: event => root.keyPressed(event)

    CardState {
        id: display

        hovered: pointer.hovered
        pressed: root.pressed
        showDelay: Style.revealDelay
        hideDelay: Style.hideDelay
    }

    component Resize: NumberAnimation {
        duration: display.open ? Style.cardEnter : Style.cardExit
        easing.type: Style.easing
    }

    Behavior on width {
        Resize {}
    }
    Behavior on height {
        Resize {}
    }
    Behavior on radius {
        Resize {}
    }
    Behavior on color {
        ColorAnimation {
            duration: Style.durationFast
        }
    }

    HoverHandler {
        id: pointer
    }
}
