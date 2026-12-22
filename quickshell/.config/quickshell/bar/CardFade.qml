import QtQuick
import "../theme"

SequentialAnimation {
    id: root

    required property bool entering

    PauseAnimation {
        duration: root.entering ? 80 : 0
    }
    NumberAnimation {
        duration: root.entering ? Style.durationFast : 85
    }
}
