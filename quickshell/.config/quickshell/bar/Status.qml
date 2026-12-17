pragma ComponentBehavior: Bound

import QtQuick

// The tray drawer, system, volume, battery (laptops), and power.
Pill {
    Tray {}

    System {}

    Volume {}

    Battery {}

    Power {}
}
