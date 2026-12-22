pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.UPower
import "logic.js" as Logic

// Laptop battery and power profile from UPower. Hidden on machines without a battery.
Singleton {
    id: root

    // Pick the physical battery rather than displayDevice, which can include
    // phantom USB-C power-supply entries on laptops.
    readonly property UPowerDevice device: {
        const batteries = UPower.devices.values.filter(d => d.isLaptopBattery && d.powerSupply && d.isPresent);
        if (batteries.length > 0)
            return batteries[0];
        return UPower.displayDevice.isLaptopBattery ? UPower.displayDevice : null;
    }

    readonly property bool present: device !== null && device.ready && device.isPresent
    readonly property int percent: present ? Math.max(0, Math.min(100, Math.round(device.percentage * 100))) : 0
    readonly property bool onBattery: UPower.onBattery
    readonly property bool charging: present && device.state === UPowerDeviceState.Charging
    readonly property bool discharging: present && device.state === UPowerDeviceState.Discharging
    readonly property bool waiting: present && device.state === UPowerDeviceState.PendingCharge
    readonly property bool full: present && device.state === UPowerDeviceState.FullyCharged
    readonly property string level: present ? Logic.batteryLevel(percent, charging || waiting, full) : "normal"
    readonly property real changeRate: present ? device.changeRate : 0
    readonly property double timeRemaining: charging ? device.timeToFull : discharging ? device.timeToEmpty : 0
    readonly property bool healthSupported: present && device.healthSupported
    readonly property int healthPercent: healthSupported ? Math.round(device.healthPercentage) : 0

    readonly property int profile: PowerProfiles.profile
    readonly property bool hasPerformanceProfile: PowerProfiles.hasPerformanceProfile

    function setProfile(nextProfile: int): void {
        PowerProfiles.profile = nextProfile;
    }
}
