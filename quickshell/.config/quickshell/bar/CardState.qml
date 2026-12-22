import QtQuick

// A hover preview may become a pinned view. A dismissal suppresses any
// pending reveal until the pointer leaves and enters again.
QtObject {
    id: root

    required property int showDelay
    required property int hideDelay
    property bool hovered: false
    property bool pressed: false
    property bool preview: false
    property bool pinned: false
    readonly property bool expanded: preview || pinned
    // A neighboring card may still be folding away when the dwell ends.
    property bool canExpand: true
    readonly property bool open: expanded && canExpand
    property bool suppressed: false

    function dismiss(): void {
        timer.stop();
        suppressed = hovered;
        preview = false;
        pinned = false;
    }

    function toggle(keepPreview: bool): void {
        timer.stop();
        if (!pinned) {
            pinned = true;
            preview = false;
        } else if (keepPreview && hovered) {
            preview = true;
            pinned = false;
        } else {
            dismiss();
        }
    }

    function schedule(): void {
        timer.stop();
        if (!canExpand && (!hovered || pressed))
            preview = false;
        if (!pressed && !pinned && !suppressed && hovered !== preview)
            timer.start();
    }

    onHoveredChanged: {
        suppressed = false;
        schedule();
    }
    onPressedChanged: schedule()

    property Timer timer: Timer {
        interval: root.hovered ? root.showDelay : root.hideDelay
        onTriggered: root.preview = root.hovered
    }
}
