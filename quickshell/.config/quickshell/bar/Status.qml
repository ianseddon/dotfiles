pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../theme"

// Warning readings extend to the left. Opening the attached panel keeps all
// buttons in their resting positions.
Pill {
    id: root

    required property CardState display
    required property CardState volumeView
    required property CardState batteryView
    readonly property alias battery: charge
    readonly property alias volume: speaker
    readonly property bool expanded: display.open || volumeView.open || batteryView.open
    // Keep existing drawer widths while media is pinned.
    required property bool allowReveals
    readonly property bool gaugeHovered: pointer.hovered
    readonly property bool gaugePressed: tap.pressed

    alignRight: true
    clip: true
    radius: expanded ? 7 : height / 2
    bottomLeftRadius: expanded ? 0 : radius
    bottomRightRadius: expanded ? 0 : radius
    color: expanded ? Qt.alpha(Theme.darkerBackground, 0.97) : Qt.alpha(Theme.background, Style.pillOpacity)
    border.color: expanded ? "transparent" : Theme.lighterBackground

    System {
        id: warnings
    }

    Tray {
        enabled: root.allowReveals
    }

    Icon {
        // Extend the target into the existing spacing on both sides.
        Layout.leftMargin: -Style.spaceXs
        Layout.rightMargin: -Style.spaceXs
        Layout.preferredWidth: implicitWidth + 2 * Style.spaceXs
        Layout.preferredHeight: Style.barHeight
        text: "\u{f029a}"
        color: warnings.level !== "normal" ? Theme.levelColour(warnings.level) : root.display.open || pointer.hovered ? Theme.accent : Theme.darkForeground

        HoverHandler {
            id: pointer
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            id: tap
            onTapped: root.display.toggle(false)
        }
    }

    Volume {
        id: speaker
        display: root.volumeView
    }

    Battery {
        id: charge
        display: root.batteryView
    }

    Power {}
}
