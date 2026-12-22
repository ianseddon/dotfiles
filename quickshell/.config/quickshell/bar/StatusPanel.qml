pragma ComponentBehavior: Bound

import QtQuick
import "../theme"

// The right edge stays aligned with the status pill while the card unfolds.
Rectangle {
    id: root

    default property alias content: rows.data
    required property string title
    property string caption: ""
    required property int maxRowsHeight
    required property bool open
    required property real pillWidth
    readonly property bool hovered: pointer.hovered
    readonly property int maxHeight: header.height + maxRowsHeight + 18

    width: open ? Math.max(354, pillWidth) : pillWidth
    height: open ? body.implicitHeight + 18 : 0
    visible: height > 0
    clip: true
    color: Qt.alpha(Theme.darkerBackground, 0.97)
    radius: 7
    topRightRadius: 0

    component Resize: NumberAnimation {
        duration: root.open ? Style.cardEnter : Style.cardExit
        easing.type: Style.easing
    }
    Behavior on width {
        Resize {}
    }
    Behavior on height {
        Resize {}
    }

    HoverHandler {
        id: pointer
    }

    Column {
        id: body

        anchors.right: parent.right
        anchors.rightMargin: Style.spaceLg
        y: 10
        width: Math.max(354, root.pillWidth) - 2 * Style.spaceLg
        opacity: root.open ? 1 : 0

        Behavior on opacity {
            CardFade {
                entering: root.open
            }
        }

        Item {
            id: header

            width: parent.width
            height: 32
            Label {
                text: root.title
                font.pixelSize: Style.fontSizeLarge
                font.weight: Font.DemiBold
                color: Theme.brightForeground
            }
            Label {
                anchors.right: parent.right
                y: 3
                text: root.caption
                font.family: Theme.fontMono
                font.pixelSize: Style.fontSizeSmall
                opacity: 0.9
            }
            CardRule {
                anchors.bottom: parent.bottom
                width: parent.width
                tickWidth: Style.spaceXl
            }
        }

        Column {
            id: rows
            width: parent.width
        }
    }
}
