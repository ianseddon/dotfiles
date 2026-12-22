pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../theme"
import "../services"
import "../services/logic.js" as Logic

RowLayout {
    id: root

    required property CardState display
    readonly property bool hovered: pointer.hovered
    readonly property bool pressed: tap.pressed

    visible: Battery.present
    onVisibleChanged: {
        if (!visible)
            display.dismiss();
    }
    spacing: Style.spaceXs
    Layout.leftMargin: -Style.spaceXs
    Layout.rightMargin: -Style.spaceXs
    Layout.preferredHeight: Style.barHeight

    HoverHandler {
        id: pointer
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        id: tap
        onTapped: root.display.toggle(false)
    }

    Icon {
        Layout.leftMargin: Style.spaceXs
        Layout.rightMargin: Style.spaceXs
        text: Logic.batteryIcon(Battery)
        color: Battery.level !== "normal" ? Theme.levelColour(Battery.level) : Battery.charging ? Theme.green : pointer.hovered || root.display.open ? Theme.accent : Theme.darkForeground
    }

    Reveal {
        shown: Battery.level !== "normal"

        Label {
            text: `${Battery.percent}%`
            color: Theme.levelColour(Battery.level)
            font.family: Theme.fontMono
            font.pixelSize: 12
        }
    }
}
