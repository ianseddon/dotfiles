pragma ComponentBehavior: Bound

import QtQuick
import "../theme"
import "../services/logic.js" as Logic

// Monday first with ISO week numbers. The clock owns focus and open state.
Column {
    id: root

    required property date today
    property int year: today.getFullYear()
    property int month: today.getMonth()
    readonly property int cellWidth: 30
    readonly property int cellHeight: 29
    // Weekday header followed by up to six weeks.
    readonly property int maxHeight: heading.height + spacing + 7 * cellHeight

    readonly property var cells: {
        const result = [];
        for (const week of Logic.calendar(year, month)) {
            result.push({
                kind: "week",
                text: String(week.week)
            });
            for (const day of week.days)
                result.push({
                    kind: "day",
                    text: String(day.day),
                    inMonth: day.inMonth,
                    today: day.inMonth && day.date.toDateString() === root.today.toDateString()
                });
        }
        return result;
    }

    function reset(): void {
        year = today.getFullYear();
        month = today.getMonth();
    }

    function step(delta: int): void {
        const first = new Date(year, month + delta, 1);
        year = first.getFullYear();
        month = first.getMonth();
    }

    spacing: Style.spaceSm

    WheelSteps {
        onStep: direction => root.step(-direction)
    }

    component Arrow: Icon {
        id: arrow
        required property int direction
        width: root.cellWidth
        height: Style.barHeight
        color: hover.hovered ? Theme.brightForeground : Theme.accent
        text: direction < 0 ? "\u{f0141}" : "\u{f0142}"

        HoverHandler {
            id: hover
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            onTapped: root.step(arrow.direction)
        }
    }

    Item {
        id: heading

        width: grid.width
        height: 37

        Arrow {
            anchors.left: parent.left
            direction: -1
        }

        Label {
            anchors.centerIn: parent
            text: Qt.formatDate(new Date(root.year, root.month, 1), "MMMM yyyy")
            color: Theme.brightForeground
            font.family: Theme.fontSans
            font.pixelSize: 16
            font.weight: Font.DemiBold
        }

        Arrow {
            anchors.right: parent.right
            direction: 1
        }

        CardRule {
            anchors.bottom: parent.bottom
            width: parent.width
            tickWidth: Style.spaceXl
        }
    }

    Grid {
        id: grid

        columns: 8

        Repeater {
            model: ["WK", "MO", "TU", "WE", "TH", "FR", "SA", "SU"]

            Label {
                required property string modelData

                width: root.cellWidth
                height: root.cellHeight
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                color: Theme.accent
                font.family: Theme.fontMono
                font.pixelSize: 12
            }
        }

        Repeater {
            model: root.cells

            Item {
                id: cellItem

                required property var modelData

                width: root.cellWidth
                height: root.cellHeight

                Rectangle {
                    anchors.centerIn: parent
                    width: Style.spaceXl
                    height: width
                    radius: Style.spaceXs
                    color: Theme.accent
                    visible: cellItem.modelData.kind === "day" && cellItem.modelData.today
                }

                Label {
                    anchors.centerIn: parent
                    text: cellItem.modelData.text
                    font.family: Theme.fontMono
                    font.pixelSize: cellItem.modelData.kind === "week" ? Style.fontSizeSmall : Style.fontSize
                    color: cellItem.modelData.today ? Theme.textOn(Theme.accent) : Theme.foreground
                    opacity: cellItem.modelData.kind === "week" ? 0.8 : cellItem.modelData.inMonth ? 1 : 0.7
                }
            }
        }
    }
}
