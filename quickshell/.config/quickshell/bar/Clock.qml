pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../theme"

CardWindow {
    id: root

    readonly property int dateWidth: Math.max(228, dateRow.implicitWidth + 2 * Style.spaceLg)
    readonly property int monthWidth: calendar.implicitWidth + 2 * Style.spaceLg

    implicitWidth: Math.max(dateWidth, monthWidth)
    implicitHeight: Style.barGap + calendar.y + calendar.maxHeight + Style.spaceLg
    compactWidth: 76
    expandedWidth: view.pinned ? monthWidth : dateWidth
    expandedHeight: view.pinned ? calendar.y + calendar.implicitHeight + Style.spaceLg : 62
    pressed: tap.pressed
    onKeyPressed: event => {
        if (event.key === Qt.Key_Left)
            calendar.step(-1);
        else if (event.key === Qt.Key_Right)
            calendar.step(1);
    }

    SystemClock {
        id: clock

        precision: SystemClock.Minutes
    }

    Item {
        width: parent.width
        height: root.view.preview ? parent.height : Style.barHeight

        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            height: Style.barHeight
            text: Qt.formatTime(clock.date, "HH:mm")
            color: Theme.brightForeground
            font.family: Style.clockFont
            font.bold: true
            font.pixelSize: root.view.expanded ? 19 : 17
        }

        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            id: tap
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            onTapped: root.view.toggle(false)
        }
    }

    Row {
        id: dateRow

        anchors.horizontalCenter: parent.horizontalCenter
        y: Style.barHeight + 1
        opacity: root.view.preview ? 1 : 0

        Behavior on opacity {
            CardFade {
                entering: root.view.preview
            }
        }

        DateLabel {
            text: Qt.formatDate(clock.date, "dddd")
        }
        DateLabel {
            color: Theme.accent
            text: " // "
        }
        DateLabel {
            text: Qt.formatDate(clock.date, "dd MMM yyyy")
        }
    }

    CardRule {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Style.barHeight + 23
        width: root.dateWidth - 2 * Style.spaceLg
        tickWidth: 18
        opacity: dateRow.opacity
    }

    Calendar {
        id: calendar

        anchors.horizontalCenter: parent.horizontalCenter
        y: Style.barHeight + Style.spaceXs
        today: clock.date
        enabled: root.view.pinned
        onEnabledChanged: {
            if (enabled)
                reset();
        }
        opacity: root.view.pinned ? 1 : 0

        Behavior on opacity {
            CardFade {
                entering: root.view.pinned
            }
        }
    }

    component DateLabel: Label {
        font.family: Theme.fontMono
        font.pixelSize: 12
        font.capitalization: Font.AllUppercase
    }
}
