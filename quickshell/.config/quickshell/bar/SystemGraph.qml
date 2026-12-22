pragma ComponentBehavior: Bound

import QtQuick
import "../services"

// Each column is one two-second sample. Leave gaps on the left while the
// minute fills, and keep a fixed 0–100 scale as readings change.
Canvas {
    id: root

    required property var samples
    required property color tint

    implicitWidth: 85
    implicitHeight: 32
    onSamplesChanged: {
        if (visible)
            requestPaint();
    }
    onTintChanged: {
        if (visible)
            requestPaint();
    }
    onVisibleChanged: {
        if (visible)
            requestPaint();
    }
    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        ctx.fillStyle = tint;
        const step = (width - 4) / (SystemStats.historySize - 1);
        for (let i = 0; i < samples.length; ++i) {
            const x = width - 2 - step * (samples.length - i - 1);
            const value = Math.max(0, Math.min(100, samples[i]));
            const y = Math.round(height - 2 - value * (height - 4) / 100);
            ctx.globalAlpha = 1;
            ctx.beginPath();
            ctx.arc(x, y, 1.07, 0, 2 * Math.PI);
            ctx.fill();
            for (let row = height - 2; row >= y + 2.5; row -= 2.8) {
                ctx.globalAlpha = 0.15 + 0.25 * (height - 2 - row) / (height - 2 - y);
                ctx.beginPath();
                ctx.arc(x, row, 0.83, 0, 2 * Math.PI);
                ctx.fill();
            }
        }
    }
}
