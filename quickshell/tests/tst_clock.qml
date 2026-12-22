// Run from the repo root: QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input quickshell/tests
import QtQuick
import QtTest
import "../.config/quickshell/bar"

TestCase {
    id: root

    name: "ClockState"

    Component {
        id: clockState

        CardState {
            showDelay: 30
            hideDelay: 60
        }
    }

    property CardState clock

    SignalSpy {
        id: dateChanges

        target: root.clock
        signalName: "previewChanged"
    }

    function init() {
        clock = createTemporaryObject(clockState, this);
        dateChanges.clear();
    }

    function test_brushing_past_does_not_reveal_the_date() {
        clock.hovered = true;
        compare(clock.preview, false);
        clock.hovered = false;
        wait(clock.showDelay + clock.hideDelay);
        compare(dateChanges.count, 0);
        compare(clock.pinned, false);
    }

    function test_returning_during_the_grace_period_keeps_the_date() {
        clock.hovered = true;
        tryCompare(clock, "preview", true);
        clock.hovered = false;
        compare(clock.preview, true);
        clock.hovered = true;
        wait(2 * clock.hideDelay);
        compare(dateChanges.count, 1);
        clock.hovered = false;
        tryCompare(clock, "preview", false);
    }

    function test_click_before_reveal_then_dismiss_requires_a_new_hover() {
        clock.hovered = true;
        clock.toggle(false);
        compare(clock.pinned, true);
        compare(clock.preview, false);
        clock.dismiss();
        compare(clock.pinned, false);
        wait(2 * clock.showDelay);
        compare(clock.preview, false);
        clock.hovered = false;
        clock.hovered = true;
        tryCompare(clock, "preview", true);
    }

    function test_click_during_leave_grace_pins_calendar_until_dismissed() {
        clock.hovered = true;
        tryCompare(clock, "preview", true);
        clock.hovered = false;
        clock.toggle(false);
        compare(clock.preview, false);
        wait(2 * clock.hideDelay);
        compare(clock.pinned, true);
        clock.hovered = true;
        clock.dismiss();
        wait(2 * clock.showDelay);
        compare(clock.pinned, false);
        compare(clock.preview, false);
        clock.hovered = false;
        clock.hovered = true;
        tryCompare(clock, "preview", true);
    }

    function test_second_click_closes_without_reopening_the_date() {
        clock.hovered = true;
        tryCompare(clock, "preview", true);
        clock.toggle(false);
        compare(clock.preview, false);
        compare(clock.pinned, true);
        clock.toggle(false);
        wait(2 * clock.hideDelay);
        compare(clock.pinned, false);
        compare(clock.preview, false);
    }
}
