pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../theme"

// The bar owns the reservation. Animate inside a fixed host whose input
// region follows the surface. Only a pinned card grabs keyboard focus.
PanelWindow {
    id: root

    default property alias content: card.data
    readonly property alias view: card.view
    readonly property alias surface: card
    required property real compactWidth
    required property real expandedWidth
    required property real expandedHeight
    property bool pressed: false
    signal keyPressed(var event)

    anchors.top: true
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:bar"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: card.view.pinned ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"
    mask: Region {
        item: card
        radius: card.radius
    }

    HyprlandFocusGrab {
        active: card.view.pinned
        windows: [root]
        onCleared: card.view.dismiss()
    }

    Card {
        id: card

        x: Math.round((parent.width - width) / 2)
        y: Style.barGap
        compactWidth: root.compactWidth
        expandedWidth: root.expandedWidth
        expandedHeight: root.expandedHeight
        pressed: root.pressed
        onKeyPressed: event => root.keyPressed(event)
    }
}
