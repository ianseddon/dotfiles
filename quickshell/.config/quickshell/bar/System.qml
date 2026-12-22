pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../theme"
import "../services"

// Keep abnormal values to the left of the controls so the gauge stays put.
RowLayout {
    id: root

    readonly property string level: [SystemStats.cpuLevel, SystemStats.memoryLevel, SystemStats.temperatureLevel].includes("critical") ? "critical" : [SystemStats.cpuLevel, SystemStats.memoryLevel, SystemStats.temperatureLevel].includes("warning") ? "warning" : "normal"
    visible: level !== "normal"
    spacing: Style.spaceSm

    Reading {
        glyph: "\u{f061a}"
        value: `${SystemStats.cpuAverage}%`
        level: SystemStats.cpuLevel
    }
    Reading {
        glyph: "\u{f035b}"
        value: `${SystemStats.memoryPercent}%`
        level: SystemStats.memoryLevel
    }
    Reading {
        glyph: "\u{f050f}"
        value: `${Math.round(SystemStats.temperature)}°`
        level: SystemStats.temperatureLevel
    }

    component Reading: RowLayout {
        id: reading

        required property string glyph
        required property string value
        required property string level
        visible: level !== "normal"
        spacing: Style.spaceXs

        Icon {
            text: reading.glyph
            font.pixelSize: Style.fontSizeSmall + 1
            color: Theme.levelColour(reading.level)
        }

        Label {
            text: reading.value
            font.family: Theme.fontMono
            font.pixelSize: 12
            color: Theme.levelColour(reading.level)
        }
    }
}
