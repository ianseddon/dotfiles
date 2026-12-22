// Run from the repo root: QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input quickshell/tests
import QtQuick
import QtTest
import "../.config/quickshell/services/logic.js" as Logic

TestCase {
    name: "BarLogic"

    readonly property string stat1: "cpu  100 0 100 700 100 0 0 0 0 0\ncpu0 50 0 50 350 50 0 0 0 0 0\n"
    readonly property string stat2: "cpu  160 0 140 760 140 0 0 0 0 0\ncpu0 80 0 70 380 70 0 0 0 0 0\n"

    function test_cpu_percent_from_two_samples() {
        // busy +100 (user 60, system 40); idle+iowait +100: half busy.
        compare(Logic.cpuPercent(Logic.cpuSample(stat1), Logic.cpuSample(stat2)), 50);
    }

    function test_cpu_percent_with_no_elapsed_time_is_zero() {
        compare(Logic.cpuPercent(Logic.cpuSample(stat1), Logic.cpuSample(stat1)), 0);
    }

    function test_average_of_the_last_samples() {
        compare(Logic.average([90, 100, 95]), 95);
        compare(Logic.average([]), 0);
    }

    function test_history_starts_partial_and_keeps_the_latest_minute() {
        let history = Logic.appendSample([], 0, 30);
        compare(history, [0]);
        for (let sample = 1; sample <= 32; sample++)
            history = Logic.appendSample(history, sample, 30);
        compare(history.length, 30);
        compare(history[0], 3);
        compare(history[29], 32);
    }

    function test_temperature_read_failure_does_not_plot_zero() {
        compare(Logic.temperatureCelsius("51500\n"), 51.5);
        for (const reading of ["", "   ", "NaN", "Infinity", "42000C"])
            verify(Number.isNaN(Logic.temperatureCelsius(reading)));
    }

    function test_incomplete_proc_reads_are_not_samples() {
        compare(Logic.cpuSample(""), null);
        compare(Logic.cpuSample("cpu 123 456"), null);
        compare(Logic.memory(""), null);
        compare(Logic.memory("MemTotal: 1000 kB\n"), null);
    }

    function test_memory_from_meminfo() {
        const info = Logic.memory("MemTotal:       32000000 kB\nMemFree:  1000 kB\nMemAvailable:   8000000 kB\n");
        compare(info.percent, 75);
        compare(info.usedGiB.toFixed(1), "22.9");
        compare(info.totalGiB.toFixed(1), "30.5");
    }

    function test_levels_at_and_below_each_threshold() {
        compare(Logic.level("cpu", 79), "normal");
        compare(Logic.level("cpu", 80), "warning");
        compare(Logic.level("cpu", 94), "warning");
        compare(Logic.level("cpu", 95), "critical");
        compare(Logic.level("memory", 89), "warning");
        compare(Logic.level("memory", 90), "critical");
        compare(Logic.level("temperature", 79.9), "normal");
        compare(Logic.level("temperature", 90), "critical");
    }

    function test_temperature_sensor_is_found_by_name_and_label() {
        const sensors = [
            {
                path: "/sys/class/hwmon/hwmon0",
                name: "acpitz",
                labels: {}
            },
            {
                path: "/sys/class/hwmon/hwmon5",
                name: "kraken2023",
                labels: {
                    temp1: "Coolant temp"
                }
            },
            {
                path: "/sys/class/hwmon/hwmon6",
                name: "coretemp",
                labels: {
                    temp1: "Package id 0",
                    temp2: "Core 0"
                }
            }
        ];
        compare(Logic.cpuTemperatureInput(sensors), "/sys/class/hwmon/hwmon6/temp1_input");
        compare(Logic.cpuTemperatureInput([sensors[0]]), "");
    }

    function test_volume_icons() {
        compare(Logic.volumeIcon(0.5, true), "\u{f075f}");
        compare(Logic.volumeIcon(0, false), "\u{f0581}");
        compare(Logic.volumeIcon(0.2, false), "\u{f057f}");
        compare(Logic.volumeIcon(0.5, false), "\u{f0580}");
        compare(Logic.volumeIcon(0.9, false), "\u{f057e}");
    }

    function test_volume_wheel_steps_and_limits() {
        compare(Logic.volumeStep(0.5, 1), 0.55);
        compare(Logic.volumeStep(0.5, -1), 0.45);
        compare(Logic.volumeStep(0.33, 1), 0.4);
        compare(Logic.volumeStep(0.02, -1), 0);
        compare(Logic.volumeStep(0.99, 1), 1);
        compare(Logic.volumeStep(1.25, -1), 1);
    }

    function test_output_labels_preserve_device_order_and_fallbacks() {
        compare(Logic.outputLabels([]), []);
        const sinks = [
            {
                description: "Ryzen HD Audio Controller Analog Stereo"
            },
            {
                description: "TU116 High Definition Audio Controller Digital Stereo (HDMI)"
            },
            {
                description: "ThinkPad USB-C Dock Audio Analog Stereo"
            },
            {
                description: "Renoir/Cezanne HDMI/DP Audio Controller Digital Stereo (HDMI)"
            },
            {
                description: "",
                nickname: "Headset",
                name: "bluez_output"
            },
            {
                description: "",
                nickname: "",
                name: "usb_audio"
            }
        ];
        compare(Logic.outputLabels(sinks), ["Ryzen HD Audio", "TU116 HDMI", "ThinkPad USB-C Dock", "Renoir/Cezanne HDMI/DP", "Headset", "usb_audio"]);
    }

    function test_output_labels_keep_a_distinguishing_profile() {
        const sinks = [
            {
                description: "USB DAC"
            },
            {
                description: "USB DAC Analog Stereo"
            }
        ];
        compare(Logic.outputLabels(sinks), ["USB DAC", "USB DAC Analog Stereo"]);
    }

    function test_output_labels_distinguish_identical_devices() {
        const sinks = [
            {
                id: 41,
                description: "USB DAC Analog Stereo"
            },
            {
                id: 73,
                description: "USB DAC Analog Stereo"
            }
        ];
        const labels = Logic.outputLabels(sinks);
        verify(labels[0].includes("41"));
        verify(labels[1].includes("73"));
    }

    function test_media_label() {
        compare(Logic.mediaLabel("Song", "Artist", 28), "Song – Artist");
        compare(Logic.mediaLabel("Song", "", 28), "Song");
        compare(Logic.mediaLabel("", "", 28), "");
        compare(Logic.mediaLabel("A very long song title indeed", "Someone", 20), "A very long song tit…");
    }

    function test_iso_week_numbers() {
        compare(Logic.isoWeek(new Date(2026, 0, 1)), 1);   // Thursday
        compare(Logic.isoWeek(new Date(2027, 0, 1)), 53);  // Friday: week 53 of 2026
        compare(Logic.isoWeek(new Date(2026, 10, 24)), 48);
    }

    function test_calendar_starts_on_monday_for_every_first_weekday() {
        // Months of 2026 cover every weekday as the first day.
        for (let month = 0; month < 12; month++) {
            const weeks = Logic.calendar(2026, month);
            const first = weeks[0].days;
            compare(first.length, 7);
            compare(first[0].date.getDay(), 1, `month ${month} starts on Monday`);
            const inMonth = weeks.reduce((all, w) => all.concat(w.days), []).filter(d => d.inMonth);
            compare(inMonth.length, new Date(2026, month + 1, 0).getDate());
            compare(inMonth[0].day, 1);
            verify(weeks.length >= 4 && weeks.length <= 6);
        }
        compare(Logic.calendar(2026, 10)[0].week, 44);  // November 2026 starts on a Sunday
    }

    function test_workspace_dots_for_one_monitor() {
        const workspaces = [
            {
                id: 3,
                monitor: "DP-4"
            },
            {
                id: 1,
                monitor: "DP-4"
            },
            {
                id: -98,
                monitor: "DP-4"
            },
            {
                id: 2,
                monitor: "DP-3"
            },
            {
                id: 10,
                monitor: "DP-4"
            }
        ];
        compare(Logic.workspaceIds(workspaces, "DP-4"), [1, 3, 10]);
        compare(Logic.workspaceIds(workspaces, "DP-3"), [2]);
    }

    function test_systemctl_show_parsing() {
        const show = Logic.parseShow("Result=success\nExecMainExitTimestamp=@1764000000\nEmpty=\n");
        compare(show.Result, "success");
        compare(show.ExecMainExitTimestamp, "@1764000000");
        compare(show.Empty, "");
    }

    function test_backup_problems() {
        const now = 1764000000;
        compare(Logic.backupProblems({
            Result: "success",
            ExecMainExitTimestamp: `@${now - 3600}`
        }, now), []);
        const overdue = Logic.backupProblems({
            Result: "success",
            ExecMainExitTimestamp: `@${now - 4 * 3600}`
        }, now);
        compare(overdue.length, 1);
        compare(overdue[0].severity, "warning");
        verify(overdue[0].title.indexOf("overdue") >= 0);
        const failed = Logic.backupProblems({
            Result: "exit-code",
            ExecMainExitTimestamp: `@${now - 600}`
        }, now);
        compare(failed[0].severity, "critical");
        // Never ran this boot: no timestamp, nothing to report yet.
        compare(Logic.backupProblems({
            Result: "success",
            ExecMainExitTimestamp: ""
        }, now), []);
    }

    function test_tailscale_problems() {
        compare(Logic.tailscaleProblems('{"BackendState": "Running"}'), []);
        compare(Logic.tailscaleProblems('{"BackendState": "Stopped"}')[0].severity, "warning");
        compare(Logic.tailscaleProblems("not json")[0].severity, "warning");
    }

    function test_failed_units() {
        compare(Logic.failedUnitProblems("", "system"), []);
        const problems = Logic.failedUnitProblems("foo.service loaded failed failed Foo\nbar.timer loaded failed failed Bar\n", "user");
        compare(problems.length, 2);
        compare(problems[0].title, "foo.service failed");
        verify(problems[0].detail.indexOf("systemctl --user status foo.service") >= 0);
    }

    function test_worst_severity() {
        compare(Logic.worst([]), "");
        compare(Logic.worst([
            {
                severity: "warning"
            }
        ]), "warning");
        compare(Logic.worst([
            {
                severity: "warning"
            },
            {
                severity: "critical"
            }
        ]), "critical");
    }

    function test_voxtype_status() {
        compare(Logic.dictationState('{"text": "x", "alt": "idle", "class": "idle"}'), "idle");
        compare(Logic.dictationState('{"class": "recording"}'), "recording");
        compare(Logic.dictationState('{"class": "transcribing"}'), "transcribing");
        compare(Logic.dictationState("garbage"), "unknown");
    }

    function test_battery_levels() {
        compare(Logic.batteryLevel(21, false, false), "normal");
        compare(Logic.batteryLevel(20, false, false), "warning");
        compare(Logic.batteryLevel(11, false, false), "warning");
        compare(Logic.batteryLevel(10, false, false), "critical");
        compare(Logic.batteryLevel(0, false, false), "critical");
        compare(Logic.batteryLevel(5, true, false), "normal");
        compare(Logic.batteryLevel(5, false, true), "normal");
    }

    function test_battery_icons() {
        compare(Logic.batteryIcon({
            percent: 40,
            charging: true,
            level: "normal"
        }), "\u{f0084}");
        compare(Logic.batteryIcon({
            percent: 80,
            full: true,
            level: "normal"
        }), "\u{f0079}");
        compare(Logic.batteryIcon({
            percent: 96,
            level: "normal"
        }), "\u{f0079}");
        compare(Logic.batteryIcon({
            percent: 8,
            level: "critical"
        }), "\u{f0083}");
        compare(Logic.batteryIcon({
            percent: 50,
            level: "normal"
        }), "\u{f007e}");
    }

    function test_battery_waiting_at_low_charge_has_no_alert_icon() {
        compare(Logic.batteryIcon({
            percent: 8,
            charging: false,
            full: false,
            level: "normal"
        }), "\u{f007a}");
    }

    function test_battery_duration() {
        compare(Logic.batteryDuration(-1), "");
        compare(Logic.batteryDuration(0), "");
        compare(Logic.batteryDuration(NaN), "");
        compare(Logic.batteryDuration(Infinity), "");
        compare(Logic.batteryDuration(29), "<1m");
        compare(Logic.batteryDuration(30), "1m");
        compare(Logic.batteryDuration(1800), "30m");
        compare(Logic.batteryDuration(3600), "1h");
        compare(Logic.batteryDuration(8100), "2h 15m");
    }

    function test_battery_full_and_idle_ignore_stale_estimates() {
        compare(Logic.batteryStatus({
            full: true,
            onBattery: false,
            timeRemaining: 1800
        }), "Full on AC");
        compare(Logic.batteryStatus({
            full: true,
            onBattery: true,
            timeRemaining: 1800
        }), "Full");
        compare(Logic.batteryStatus({
            onBattery: false,
            timeRemaining: 1800
        }), "Plugged in");
        compare(Logic.batteryStatus({
            onBattery: true,
            timeRemaining: 1800
        }), "On battery");
    }

    function test_battery_active_time_estimates() {
        compare(Logic.batteryStatus({
            charging: true,
            onBattery: false,
            timeRemaining: 2280
        }), "Charging · 38m to full");
        compare(Logic.batteryStatus({
            charging: true,
            onBattery: false,
            timeRemaining: 0
        }), "Charging");
        compare(Logic.batteryStatus({
            discharging: true,
            onBattery: true,
            timeRemaining: 11520
        }), "On battery · 3h 12m left");
        compare(Logic.batteryStatus({
            discharging: true,
            onBattery: false,
            timeRemaining: 11520
        }), "Discharging · 3h 12m left");
        compare(Logic.batteryStatus({
            discharging: true,
            onBattery: true,
            timeRemaining: -1
        }), "On battery");
    }

    function test_battery_rate_only_when_active_and_measurable() {
        compare(Logic.batteryRate(false, 12.34), "");
        compare(Logic.batteryRate(true, 0.1), "");
        compare(Logic.batteryRate(true, NaN), "");
        compare(Logic.batteryRate(true, Infinity), "");
        compare(Logic.batteryRate(true, 12.34), "12.3 W");
    }
}
