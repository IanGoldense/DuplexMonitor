pragma ComponentBehavior: Bound

import QtQuick
import "lib/Geometry.js" as Geometry
import "lib/Paint.js" as Paint

Item {
    id: root
    required property GpuStore store
    required property GraphStyle style
    property bool freeze: false
    signal rendered(real elapsed)
    readonly property bool hasTrace: tracePresent
    property bool tracePresent: false
    readonly property bool inspecting: hover.hovered && hover.point.position.x <= area.right
                                      && hover.point.position.x >= area.x && !root.style.reduced
    readonly property double inspectionTime: inspecting
                                              ? Geometry.timeForX(hover.point.position.x, renderTime, store.historyMs, area)
                                              : -1
    readonly property real inspectionAge: (renderTime - inspectionTime) / 1000
    readonly property var area: Geometry.plot(canvas.width, canvas.height,
                                style.showBorder ? style.borderWidth : style.axisWidth,
                                style.clearance)
    property double renderTime: store.now

    onAreaChanged: canvas.repaint()
    Connections {
        target: root.style
        function onPaintChanged() { canvas.repaint(); }
    }
    Connections {
        target: root.store
        function onFrame() {
            const present = root.store.devices.some(entry => entry.history.some(sample => sample.value !== null));
            const needsPaint = present || root.tracePresent;
            root.tracePresent = present;
            root.renderTime = root.clock();
            if (needsPaint)
                canvas.repaint();
        }
    }

    function clock() {
        return !root.freeze && root.style.smooth && !root.style.reduced
                ? Math.max(root.store.now, Date.now()) : root.store.now;
    }

    function timeLabel(ageMs) {
        const age = ageMs / 1000;
        const minutes = Math.floor(age / 60);
        const seconds = age % 60;
        const secondsText = seconds.toLocaleString(Qt.locale(), "f", Number.isInteger(seconds) ? 0 : 1);
        if (minutes === 0)
            return qsTr("−%1 s").arg(secondsText);
        return seconds === 0 ? qsTr("−%1 min").arg(minutes)
                             : qsTr("−%1 min %2 s").arg(minutes).arg(secondsText);
    }

    Timer {
        interval: Math.round(1000 / root.style.framesPerSecond)
        repeat: true
        running: root.visible && root.Window.window?.visible === true
                 && root.style.smooth && !root.style.reduced && !root.freeze && root.hasTrace
        onTriggered: {
            root.renderTime = root.clock();
            canvas.repaint();
        }
    }

    TextMetrics {
        id: scaleMetrics
        text: "100%"
        font.family: root.style.fontFamily
        font.pixelSize: root.style.labelSize
    }
    Repeater {
        model: root.style.showLabels ? [100, 0, 100] : []
        Text {
            required property int index
            required property int modelData
            x: 0
            width: Math.ceil(scaleMetrics.advanceWidth)
            y: canvas.y + [root.area.top, root.area.center, root.area.bottom][index] - height / 2
            text: qsTr("%1%").arg(modelData)
            horizontalAlignment: Text.AlignRight
            color: root.style.foreground
            font: scaleMetrics.font
        }
    }
    Canvas {
        id: canvas
        x: root.style.showLabels ? Math.ceil(scaleMetrics.advanceWidth) + 4 : 0
        y: root.style.showLabels ? Math.ceil(scaleMetrics.height / 2) : 0
        width: Math.max(1, root.width - x)
        height: Math.max(1, root.height - y - (root.style.showLabels ? Math.ceil(scaleMetrics.height) + 2 : 0))
        contextType: "2d"
        renderTarget: Canvas.Image

        function repaint() {
            if (visible && root.Window.window?.visible !== false)
                requestPaint();
        }
        onVisibleChanged: repaint()
        onAvailableChanged: repaint()
        Connections {
            target: root.Window.window
            function onVisibleChanged() { canvas.repaint(); }
        }
        onPaint: {
            const ctx = getContext("2d");
            if (!ctx)
                return;
            const start = Date.now();
            ctx.clearRect(0, 0, width, height);
            Paint.draw(ctx, root.area, root.store.devices, root.renderTime,
                       root.store.historyMs, root.style.paint);
            root.rendered(Date.now() - start);
        }

        HoverHandler { id: hover }
        Rectangle {
            visible: opacity > 0
            x: Math.floor(hover.point.position.x)
            y: root.area.top
            width: 1
            height: root.area.bottom - y
            color: root.style.foreground
            opacity: root.inspecting ? 0.48 : 0
            Behavior on opacity {
                enabled: root.style.supplementary && !root.style.reduced && root.visible
                NumberAnimation { duration: root.style.hoverDuration }
            }
        }
        Text {
            visible: root.inspecting
            x: Math.max(root.area.x + 2, Math.min(hover.point.position.x + 5, root.area.right - width - 2))
            y: root.area.top + 2
            padding: 3
            text: qsTr("−%1 s").arg(root.inspectionAge.toFixed(1))
            font: scaleMetrics.font
            color: root.style.foreground
            Rectangle {
                anchors.fill: parent
                z: -1
                color: root.style.background
            }
        }
    }
    component TimeLabel: Text {
        visible: root.style.showLabels
        anchors.bottom: root.bottom
        color: root.style.foreground
        font: scaleMetrics.font
    }
    TimeLabel {
        id: oldestLabel
        objectName: "oldestTimeLabel"
        x: canvas.x + root.area.x
        text: root.timeLabel(root.store.historyMs)
    }
    TimeLabel {
        objectName: "middleTimeLabel"
        x: canvas.x + (root.area.x + root.area.right - width) / 2
        visible: root.style.showLabels && x >= oldestLabel.x + oldestLabel.width + 8
                 && x + width + 8 <= newestLabel.x
        text: root.timeLabel(root.store.historyMs / 2)
    }
    TimeLabel {
        id: newestLabel
        objectName: "newestTimeLabel"
        x: canvas.x + root.area.right - width
        text: qsTr("Now")
    }
}
