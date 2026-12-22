// Run from the repo root: QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input quickshell/tests
import QtQuick
import QtTest
import "../.config/quickshell/bar"
import "../.config/quickshell/services/logic.js" as Logic

TestCase {
    id: root

    name: "Media"

    Component {
        id: mediaState

        CardState {
            showDelay: 30
            hideDelay: 60
        }
    }

    property CardState card

    SignalSpy {
        id: expansions

        target: root.card
        signalName: "expandedChanged"
    }

    function init() {
        card = createTemporaryObject(mediaState, this);
        expansions.clear();
    }

    function test_press_defers_reveal_until_release() {
        card.hovered = true;
        card.pressed = true;
        wait(2 * card.showDelay);
        compare(card.expanded, false);
        card.pressed = false;
        tryCompare(card, "expanded", true);
    }

    function test_leaving_during_a_press_keeps_controls_until_release() {
        card.hovered = true;
        tryCompare(card, "expanded", true);
        card.pressed = true;
        card.hovered = false;
        wait(2 * card.hideDelay);
        compare(card.expanded, true);
        card.pressed = false;
        tryCompare(card, "expanded", false);
    }

    function test_pinning_and_unpinning_inside_keeps_the_same_player_open() {
        card.hovered = true;
        tryCompare(card, "expanded", true);
        card.toggle(true);
        compare(card.pinned, true);
        card.hovered = false;
        wait(2 * card.hideDelay);
        compare(card.expanded, true);
        card.hovered = true;
        card.toggle(true);
        compare(card.pinned, false);
        compare(card.preview, true);
        compare(expansions.count, 1);
        card.hovered = false;
        tryCompare(card, "expanded", false);
    }

    function test_unpinning_outside_closes_immediately() {
        card.hovered = true;
        card.toggle(true);
        card.hovered = false;
        card.toggle(true);
        compare(card.expanded, false);
    }

    function test_dismiss_during_press_cancels_reveal_even_after_release() {
        card.hovered = true;
        card.pressed = true;
        card.dismiss();
        card.pressed = false;
        wait(2 * card.showDelay);
        compare(expansions.count, 0);
        card.hovered = false;
        card.hovered = true;
        tryCompare(card, "expanded", true);
    }

    // The other panel is still collapsing after our hover delay has elapsed.
    function waitForHandoff() {
        card.canExpand = false;
        card.hovered = true;
        tryCompare(card, "preview", true);
        compare(card.open, false);
    }

    function test_hover_opens_as_soon_as_the_other_panel_clears() {
        waitForHandoff();
        card.canExpand = true;
        compare(card.open, true);
    }

    function test_preview_cancels_on_reversal_before_clearance() {
        waitForHandoff();
        card.hovered = false;
        card.canExpand = true;
        compare(card.open, false);
        card.hovered = true;
        tryCompare(card, "open", true);
    }

    function test_direct_pin_waits_for_clearance_even_if_pointer_leaves() {
        card.canExpand = false;
        card.hovered = true;
        card.toggle(true);
        card.hovered = false;
        wait(2 * card.hideDelay);
        compare(card.pinned, true);
        compare(card.open, false);
        card.canExpand = true;
        compare(card.open, true);
    }

    function test_dismiss_pending_pin_suppresses_reveal_until_reentry() {
        card.canExpand = false;
        card.hovered = true;
        card.toggle(true);
        card.dismiss();
        card.canExpand = true;
        wait(2 * card.showDelay);
        compare(card.open, false);
        card.hovered = false;
        card.hovered = true;
        tryCompare(card, "open", true);
    }

    function test_clearance_during_press_does_not_move_the_target() {
        waitForHandoff();
        card.pressed = true;
        card.canExpand = true;
        wait(2 * card.showDelay);
        compare(card.open, false);
        card.pressed = false;
        tryCompare(card, "open", true);
    }

    function test_transport_only_invokes_supported_actions() {
        const calls = [];
        const player = {
            canGoPrevious: false,
            canTogglePlaying: true,
            canGoNext: false,
            previous: () => calls.push("previous"),
            togglePlaying: () => calls.push("toggle"),
            next: () => calls.push("next")
        };
        for (const action of ["previous", "toggle", "next", "unknown"]) {
            compare(Logic.mediaCan(null, action), false);
            Logic.mediaAction(null, action);
            compare(Logic.mediaCan(player, action), action === "toggle");
            Logic.mediaAction(player, action);
        }
        compare(calls, ["toggle"]);
        player.canTogglePlaying = false;
        player.canGoPrevious = true;
        player.canGoNext = true;
        Logic.mediaAction(player, "previous");
        Logic.mediaAction(player, "toggle");
        Logic.mediaAction(player, "next");
        compare(calls, ["toggle", "previous", "next"]);
    }

    function test_progress_requires_a_known_position_and_duration() {
        const player = {
            positionSupported: true,
            lengthSupported: true,
            position: 0,
            length: 180
        };
        compare(Logic.mediaHasProgress(null), false);
        compare(Logic.mediaHasProgress(player), true);
        for (const invalid of [
            {
                positionSupported: false
            },
            {
                lengthSupported: false
            },
            {
                position: -1
            },
            {
                position: NaN
            },
            {
                length: 0
            },
            {
                length: Infinity
            }
        ])
            compare(Logic.mediaHasProgress(Object.assign({}, player, invalid)), false);
    }
}
