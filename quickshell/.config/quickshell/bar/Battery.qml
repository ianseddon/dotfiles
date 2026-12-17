pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../theme"
import "../services"
import "../services/logic.js" as Logic

// Battery: icon at rest; percentage slides out on hover, or by itself while
// low. Hidden on desktops without a laptop battery.
RowLayout {
    id: root

    visible: Battery.present
    spacing: Style.spaceSm

    HoverHandler {
        id: pointer

        cursorShape: Qt.PointingHandCursor
    }

    HoverState {
        id: hover

        hovered: pointer.hovered && !popup.open
    }

    TapHandler {
        onTapped: popup.open = !popup.open
    }

    Icon {
        text: Logic.batteryIcon(Battery.percent, Battery.charging, Battery.full)
        color: Battery.level !== "normal" ? Theme.levelColour(Battery.level) : Battery.charging ? Theme.green : pointer.hovered ? Theme.foreground : Theme.darkForeground
    }

    Reveal {
        shown: hover.revealed || Battery.level !== "normal"

        Label {
            text: `${Battery.percent}%`
            color: Battery.level !== "normal" ? Theme.levelColour(Battery.level) : Theme.foreground
        }
    }

    BatteryPopup {
        id: popup

        owner: root
    }
}
