import QtQuick
import "../theme"

// The greeter’s rule with shorter end ticks for bar cards.
Rectangle {
    id: root

    required property int tickWidth

    height: 1
    color: Theme.lighterBackground

    Rectangle {
        width: root.tickWidth
        height: 2
        color: Theme.accent
    }

    Rectangle {
        anchors.right: parent.right
        width: root.tickWidth
        height: 2
        color: Theme.red
    }
}
