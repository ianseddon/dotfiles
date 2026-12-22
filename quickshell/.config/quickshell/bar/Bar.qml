pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../theme"

// One bar per screen: pills along the top edge, 7 px from it (Style.barGap).
// Portrait screens show only workspaces and the clock.
PanelWindow {
    id: root

    required property ShellScreen modelData
    readonly property bool portrait: modelData.height > modelData.width

    readonly property var cards: [media.view, systemView, soundView, chargeView]
    readonly property var panels: [panel, volumePanel, batteryPanel]
    readonly property bool pinned: cards.some(card => card.pinned)

    // Only one card can own a preview. A pin or an active press always wins.
    function claim(view: CardState): void {
        if (cards.some(other => other !== view && (other.pinned || other.pressed))) {
            view.dismiss();
            return;
        }
        for (const other of cards) {
            if (other !== view)
                other.dismiss();
        }
    }

    function dismissPinned(): void {
        for (const card of cards) {
            if (card.pinned)
                card.dismiss();
        }
    }

    screen: modelData
    anchors {
        top: true
        left: true
        right: true
    }
    exclusiveZone: Style.barGap + Style.barHeight
    implicitHeight: volumePanel.dragging ? modelData.height : exclusiveZone + (portrait ? 0 : Math.max(panel.maxHeight, volumePanel.maxHeight, batteryPanel.maxHeight))
    color: "transparent"
    WlrLayershell.namespace: "quickshell:bar"
    WlrLayershell.layer: WlrLayer.Top

    WlrLayershell.keyboardFocus: root.pinned ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    mask: Region {
        item: workspaces
        Region {
            x: status.x
            y: status.y
            width: status.visible ? status.width : 0
            height: status.height
        }
        Region {
            x: media.x
            y: media.y
            width: media.visible ? media.width : 0
            height: media.view.open ? media.height : Style.barHeight
            radius: media.radius
        }
        Region {
            item: panel
            radius: panel.radius
            topRightRadius: 0
        }
        Region {
            item: volumePanel
            radius: volumePanel.radius
            topRightRadius: 0
        }
        Region {
            item: batteryPanel
            radius: batteryPanel.radius
            topRightRadius: 0
        }
        // Keep the pointer on this Wayland surface throughout a level drag.
        Region {
            width: volumePanel.dragging ? root.width : 0
            height: root.height
        }
        // On very narrow screens a full tray can push media under the
        // clock. Leave the clock's actual animated bounds to its window.
        Region {
            intersection: Intersection.Subtract
            x: Math.floor((root.width - clock.width) / 2) + clock.surface.x
            y: clock.surface.y
            width: volumePanel.dragging ? 0 : clock.surface.width
            height: clock.surface.height
            radius: clock.surface.radius
        }
    }

    Workspaces {
        id: workspaces

        x: Style.barGap
        y: Style.barGap
        screen: root.modelData
    }

    Clock {
        id: clock

        screen: root.modelData
    }

    Media {
        id: media

        readonly property real clockWidth: clock.view.expanded ? clock.expandedWidth : clock.compactWidth

        // Move both pill edges in the same scene and frame. A Wayland
        // margin update on a separate window can lag behind a fast reveal.
        anchors.right: status.left
        anchors.rightMargin: Style.spaceSm
        y: Style.barGap
        availableWidth: Math.floor(status.x - 2 * Style.spaceSm - (root.modelData.width + clockWidth) / 2)
        visible: !root.portrait && player !== null
        view.canExpand: root.panels.every(other => other.height <= 0)
    }

    HyprlandFocusGrab {
        active: root.pinned
        windows: [root]
        onCleared: root.dismissPinned()
    }

    component StatusView: CardState {
        id: state

        required property StatusPanel surface
        required property bool triggerHovered

        hovered: triggerHovered || (surface.open && surface.hovered)
        showDelay: Style.revealDelay
        hideDelay: Style.hideDelay
        canExpand: (!media.visible || media.height <= Style.barHeight) && root.panels.every(other => other === surface || other.height <= 0)
        onHoveredChanged: {
            if (hovered && root.pinned && !pinned)
                dismiss();
        }
        // Crossing a neighboring icon on the way to the open card does
        // not hand off the panel until the hover dwell has completed.
        onExpandedChanged: {
            if (expanded)
                root.claim(state);
        }
    }

    StatusView {
        id: systemView

        surface: panel
        triggerHovered: controls.gaugeHovered
        pressed: controls.gaugePressed
    }

    StatusView {
        id: soundView

        surface: volumePanel
        triggerHovered: controls.volume.hovered
        pressed: controls.volume.pressed || volumePanel.dragging
    }

    StatusView {
        id: chargeView

        surface: batteryPanel
        triggerHovered: controls.battery.hovered
        pressed: controls.battery.pressed || batteryPanel.pressed
    }

    Connections {
        target: media.view
        function onHoveredChanged() {
            if (media.view.hovered)
                root.claim(media.view);
        }
    }

    // A passive TapHandler can share a click with a MouseArea. Exclude
    // the pinned player from the shield entirely, including its top row.
    MouseArea {
        id: shield

        z: 1
        containmentMask: QtObject {
            function contains(point: point): bool {
                if (soundView.pinned)
                    return !controls.volume.contains(controls.volume.mapFromItem(shield, point));
                return !media.view.pinned || !media.contains(media.mapFromItem(shield, point));
            }
        }
        enabled: root.pinned
        width: parent.width
        height: root.exclusiveZone
        acceptedButtons: Qt.AllButtons
        onClicked: root.dismissPinned()
        onWheel: event => event.accepted = true
    }

    onPortraitChanged: {
        if (portrait) {
            systemView.dismiss();
            soundView.dismiss();
            chargeView.dismiss();
        }
    }

    SystemPopup {
        id: panel

        anchors.right: parent.right
        anchors.rightMargin: Style.barGap
        y: root.exclusiveZone
        open: systemView.open && !root.portrait
        pillWidth: controls.width
        focus: systemView.pinned
        Keys.onEscapePressed: systemView.dismiss()
    }

    VolumePopup {
        id: volumePanel

        anchors.right: parent.right
        anchors.rightMargin: Style.barGap
        y: root.exclusiveZone
        open: soundView.open && !root.portrait
        pillWidth: controls.width
        focus: soundView.pinned
        Keys.onEscapePressed: soundView.dismiss()
        onDismiss: soundView.dismiss()
    }

    BatteryPopup {
        id: batteryPanel

        anchors.right: parent.right
        anchors.rightMargin: Style.barGap
        y: root.exclusiveZone
        open: chargeView.open && controls.battery.visible
        pillWidth: controls.width
        focus: chargeView.pinned
        Keys.onEscapePressed: chargeView.dismiss()
    }

    Row {
        id: status

        anchors.right: parent.right
        anchors.rightMargin: Style.barGap
        y: Style.barGap
        spacing: Style.spaceSm
        visible: !root.portrait

        HoverHandler {
            onHoveredChanged: {
                if (hovered && !media.view.pinned && !media.pressed)
                    media.view.dismiss();
            }
        }

        Indicators {}

        Status {
            id: controls
            display: systemView
            volumeView: soundView
            batteryView: chargeView
            allowReveals: !root.pinned && !volumePanel.dragging
        }
    }
}
