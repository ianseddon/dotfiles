pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../services"

StatusPanel {
    id: root

    readonly property int rowHeight: 58

    title: "System"
    caption: "Last 60 s"
    maxRowsHeight: 3 * rowHeight

    Reading {
        title: "CPU"
        value: SystemStats.cpuHistory.length ? `${SystemStats.cpuAverage}%` : "—"
        detail: SystemStats.load ? `Load ${SystemStats.load}` : ""
        level: SystemStats.cpuLevel
        samples: SystemStats.cpuHistory
        separator: false
    }
    Reading {
        title: "Memory"
        value: SystemStats.memoryHistory.length ? `${SystemStats.memoryPercent}%` : "—"
        detail: SystemStats.memoryHistory.length ? `${SystemStats.memoryUsedGiB.toFixed(1)} of ${SystemStats.memoryTotalGiB.toFixed(1)} GiB` : ""
        level: SystemStats.memoryLevel
        samples: SystemStats.memoryHistory
    }
    Reading {
        visible: SystemStats.temperatureAvailable
        title: "Temperature"
        value: `${Math.round(SystemStats.temperature)} °C`
        detail: "CPU package"
        level: SystemStats.temperatureLevel
        samples: SystemStats.temperatureHistory
    }
    component Reading: Item {
        id: reading

        required property string title
        required property string value
        required property string detail
        required property string level
        required property var samples
        property bool separator: true

        width: parent.width
        height: root.rowHeight

        Rectangle {
            visible: reading.separator
            width: parent.width
            height: Style.border
            color: Theme.lighterBackground
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: graph.x - 10
            spacing: 2
            Label {
                text: reading.title
                font.weight: Font.DemiBold
                color: Theme.lightForeground
            }
            Label {
                width: parent.width
                text: reading.detail
                font.family: Theme.fontMono
                font.pixelSize: Style.fontSizeSmall
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: 9
                elide: Text.ElideRight
                opacity: 0.88
            }
        }
        SystemGraph {
            id: graph

            anchors.right: parent.right
            anchors.rightMargin: 68
            anchors.verticalCenter: parent.verticalCenter
            samples: reading.samples
            tint: reading.level === "normal" ? Theme.accent : Theme.levelColour(reading.level)
        }
        Label {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: reading.value
            color: reading.level === "normal" ? Theme.brightForeground : Theme.levelColour(reading.level)
            font.pixelSize: 15
            font.family: Theme.fontMono
            font.weight: Font.Medium
        }
    }
}
