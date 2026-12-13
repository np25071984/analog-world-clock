/*
    SPDX-FileCopyrightText: 2026 Nikolai Poriadin
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    readonly property int maxClocks: 12

    // [{ zone: "Europe/Paris", label: "Paris" }, ...]
    readonly property var clocks: {
        const list = [];
        for (const entry of Plasmoid.configuration.zones) {
            const sep = entry.indexOf("|");
            const zone = (sep < 0 ? entry : entry.slice(0, sep)).trim();
            const label = sep < 0 ? "" : entry.slice(sep + 1).trim();
            if (zone !== "" && list.length < maxClocks) {
                list.push({ zone: zone, label: label });
            }
        }
        return list;
    }

    readonly property bool inPanel: Plasmoid.formFactor === PlasmaCore.Types.Horizontal
                                 || Plasmoid.formFactor === PlasmaCore.Types.Vertical

    // Milliseconds since the epoch, refreshed by the timer below.
    property double now: Date.now()

    Timer {
        interval: Plasmoid.configuration.showSeconds ? 1000 : 10000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = Date.now()
    }

    // The time engine reports each zone's current UTC offset, DST included.
    P5Support.DataSource {
        id: timeSource
        engine: "time"
        connectedSources: {
            const zones = ["Local"];
            for (const c of root.clocks) {
                if (zones.indexOf(c.zone) < 0) {
                    zones.push(c.zone);
                }
            }
            return zones;
        }
        interval: 60000
        intervalAlignment: P5Support.Types.AlignToMinute
    }

    // A zone id the system knows. Anything else (say, a typo edited into the config)
    // is shown as unknown rather than quietly showing some other time.
    function isKnownZone(zone) {
        const known = timeSource.sources;
        return zone === "Local" || !known || known.length === 0 || known.indexOf(zone) >= 0;
    }

    // The zone's UTC offset in seconds, or null while it is not known yet (or never).
    function offsetSeconds(zone) {
        if (!isKnownZone(zone)) {
            return null;
        }
        const d = timeSource.data[zone];
        if (d && d["Offset"] !== undefined) {
            return d["Offset"];
        }
        if (zone === "Local") {
            return -new Date(root.now).getTimezoneOffset() * 60;
        }
        return null;
    }

    // The zone's wall-clock time, as the UTC fields of a Date, or null if not known.
    function zoneTime(zone) {
        const offset = offsetSeconds(zone);
        return offset === null ? null : new Date(root.now + offset * 1000);
    }

    function defaultLabel(zone) {
        if (zone === "Local") {
            const d = timeSource.data["Local"];
            const city = d ? d["Timezone City"] : "";
            return city ? city.replace(/_/g, " ") : i18n("Local");
        }
        return zone.split("/").pop().replace(/_/g, " ");
    }

    function digitalText(zone) {
        const t = zoneTime(zone);
        if (!t) {
            return isKnownZone(zone) ? "" : i18n("Unknown time zone");
        }
        const local = zoneTime("Local");
        // A local Date holding the zone's hours and minutes, for locale formatting. It uses
        // 1 January 2000 so the time never lands in a local daylight-saving gap.
        const wall = new Date(2000, 0, 1, t.getUTCHours(), t.getUTCMinutes());
        let text = Qt.formatTime(wall, Qt.locale().timeFormat(Locale.ShortFormat));
        const dayDiff = Math.round((Date.UTC(t.getUTCFullYear(), t.getUTCMonth(), t.getUTCDate())
                                  - Date.UTC(local.getUTCFullYear(), local.getUTCMonth(), local.getUTCDate()))
                                  / 86400000);
        if (dayDiff > 0) {
            text += " +" + dayDiff;
        } else if (dayDiff < 0) {
            text += " −" + (-dayDiff);
        }
        return text;
    }

    // Plasma's desktop has no "keep aspect ratio" option, and its resize handles ignore a
    // widget's own size limits. So the widget corrects its height itself: after the width
    // changes, it sets the height of the desktop container it sits in so the clocks fill it.
    // This relies on how the desktop works inside; if the container is not found, the widget
    // simply resizes freely.
    property Item desktopContainer: null

    function findDesktopContainer() {
        for (let p = root.parent; p; p = p.parent) {
            if (p.layout && typeof p.layout.positionItem === "function"
                    && p.contentItem !== undefined && p.topPadding !== undefined) {
                return p;
            }
        }
        return null;
    }

    // The container size the widget last fitted, to tell which side the user dragged
    // when the pressed handle can't be found.
    property real fittedContainerWidth: -1
    property real fittedContainerHeight: -1

    // Plasma's resize handles, in its own order.
    readonly property var handleSides: ({
        0: { horizontal: true, vertical: false, left: true, top: false },   // Left
        1: { horizontal: true, vertical: true, left: true, top: true },     // TopLeft
        2: { horizontal: false, vertical: true, left: false, top: true },   // Top
        3: { horizontal: true, vertical: true, left: false, top: true },    // TopRight
        4: { horizontal: true, vertical: false, left: false, top: false },  // Right
        5: { horizontal: true, vertical: true, left: false, top: false },   // BottomRight
        6: { horizontal: false, vertical: true, left: false, top: false },  // Bottom
        7: { horizontal: true, vertical: true, left: true, top: false }     // BottomLeft
    })

    // The handle being dragged, or null.
    function pressedHandle(item) {
        if (!item) {
            return null;
        }
        if (item.resizeCorner !== undefined && item.pressed === true) {
            return item;
        }
        for (const child of item.children) {
            const found = pressedHandle(child);
            if (found) {
                return found;
            }
        }
        return null;
    }

    function fitContainerHeight() {
        if (!desktopContainer) {
            desktopContainer = findDesktopContainer();
        }
        const c = desktopContainer;
        const board = root.fullRepresentationItem;
        if (!c || !board || root.inPanel || root.clocks.length === 0 || board.width <= 0) {
            return;
        }
        // Whatever the container adds around the widget (background margins).
        const extraW = c.width - board.width;
        const extraH = c.height - board.height;

        // The arrangement or the number of clocks changed: keep the clocks' size instead.
        if (board.columns !== fittedColumns || board.rows !== fittedRows) {
            resizeKeepingClockSize(c, board, extraW, extraH);
            return;
        }

        const handle = pressedHandle(c.configOverlayItem);
        const sides = handle ? handleSides[handle.resizeCorner] : null;

        let followHeight; // true: the height follows the width; false: the width follows the height
        if (sides && !(sides.horizontal && sides.vertical)) {
            followHeight = sides.horizontal;
        } else {
            const widthChanged = Math.abs(c.width - fittedContainerWidth) > 0.5;
            const heightChanged = Math.abs(c.height - fittedContainerHeight) > 0.5;
            followHeight = !(heightChanged && !widthChanged);
        }

        if (followHeight) {
            const wantedH = Math.round(extraH + board.heightForWidth(board.width));
            if (Math.abs(c.height - wantedH) > 1) {
                // Dragging a top handle keeps the bottom edge where it is.
                if (sides && sides.top) {
                    c.y += c.height - wantedH;
                }
                c.height = wantedH;
            }
        } else {
            const wantedW = Math.round(extraW + board.widthForHeight(board.height));
            if (Math.abs(c.width - wantedW) > 1) {
                // Dragging a left handle keeps the right edge where it is.
                if (sides && sides.left) {
                    c.x += c.width - wantedW;
                }
                c.width = wantedW;
            }
        }
        rememberFit(c, board, extraW);
    }

    property int fittedColumns: -1
    property int fittedRows: -1
    property real fittedDiameter: -1

    function rememberFit(c, board, extraW) {
        fittedContainerWidth = c.width;
        fittedContainerHeight = c.height;
        fittedColumns = board.columns;
        fittedRows = board.rows;
        fittedDiameter = board.diameterForWidth(c.width - extraW);
    }

    // Size the widget for the current arrangement with the clocks as big as before,
    // made smaller if needed so the widget fits on the desktop.
    function resizeKeepingClockSize(c, board, extraW, extraH) {
        const area = c.layout;
        const maxW = area && area.width > 0 ? area.width : Infinity;
        const maxH = area && area.height > 0 ? area.height : Infinity;
        const minD = Kirigami.Units.gridUnit * 2;

        let d = fittedDiameter > 0 ? fittedDiameter : board.diameter;
        d = Math.max(minD, Math.floor(d));
        while (d > minD && (board.widthForDiameter(d) + extraW > maxW
                            || board.heightForDiameter(d) + extraH > maxH)) {
            d -= 2;
        }

        c.width = Math.round(board.widthForDiameter(d) + extraW);
        c.height = Math.round(board.heightForDiameter(d) + extraH);
        // Keep it on the desktop.
        if (c.x + c.width > maxW) {
            c.x = Math.max(0, maxW - c.width);
        }
        if (c.y + c.height > maxH) {
            c.y = Math.max(0, maxH - c.height);
        }
        fittedContainerWidth = c.width;
        fittedContainerHeight = c.height;
        fittedColumns = board.columns;
        fittedRows = board.rows;
        fittedDiameter = d;
    }

    // Dragging a corner changes width and height at once, which fights the fitting above,
    // so the four corner handles are hidden; the four edge handles stay.
    function hideCornerHandles(item) {
        if (!item) {
            return;
        }
        if (item.resizeCorner !== undefined) {
            const sides = handleSides[item.resizeCorner];
            if (sides && sides.horizontal && sides.vertical) {
                item.visible = false;
                item.enabled = false;
            }
            return;
        }
        for (const child of item.children) {
            hideCornerHandles(child);
        }
    }

    onDesktopContainerChanged: {
        if (desktopContainer) {
            hideCornerHandles(desktopContainer.configOverlayItem);
        }
    }

    onParentChanged: desktopContainer = findDesktopContainer()
    Component.onCompleted: desktopContainer = findDesktopContainer()

    Connections {
        target: root.desktopContainer
        function onConfigOverlayItemChanged() { root.hideCornerHandles(root.desktopContainer.configOverlayItem) }
        function onConfigOverlayVisibleChanged() { root.hideCornerHandles(root.desktopContainer.configOverlayItem) }
        function onWidthChanged() { Qt.callLater(root.fitContainerHeight) }
        function onHeightChanged() { Qt.callLater(root.fitContainerHeight) }
    }
    Connections {
        target: root.fullRepresentationItem
        function onFittedHeightChanged() { Qt.callLater(root.fitContainerHeight) }
        function onColumnsChanged() { Qt.callLater(root.fitContainerHeight) }
        function onRowsChanged() { Qt.callLater(root.fitContainerHeight) }
        function onWidthChanged() { Qt.callLater(root.fitContainerHeight) }
    }

    preferredRepresentation: fullRepresentation
    // Transparent by default, like the Analog Clock; "Show Background" in edit mode turns the panel back on.
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground | PlasmaCore.Types.ConfigurableBackground

    readonly property bool transparent: !inPanel
        && (Plasmoid.effectiveBackgroundHints & PlasmaCore.Types.StandardBackground) === 0
        && (Plasmoid.effectiveBackgroundHints & PlasmaCore.Types.TranslucentBackground) === 0

    toolTipMainText: i18n("Analog World Clock")
    toolTipSubText: {
        const lines = [];
        for (const c of root.clocks) {
            lines.push((c.label || root.defaultLabel(c.zone)) + ": " + root.digitalText(c.zone));
        }
        return lines.join("\n");
    }

    fullRepresentation: Item {
        id: board

        readonly property int count: Math.max(1, root.clocks.length)
        readonly property real gap: Kirigami.Units.smallSpacing * 2
        readonly property real lineHeight: textMetrics.height
        readonly property bool horizontalPanel: Plasmoid.formFactor === PlasmaCore.Types.Horizontal
        readonly property bool verticalPanel: Plasmoid.formFactor === PlasmaCore.Types.Vertical

        // 0 = one row, 1 = one column, 2 = grid. A panel always lines them up along itself.
        readonly property int columns: {
            if (horizontalPanel) {
                return count;
            }
            if (verticalPanel) {
                return 1;
            }
            switch (Plasmoid.configuration.arrangement) {
            case 1: return 1;
            case 2: return Math.ceil(Math.sqrt(count));
            default: return count;
            }
        }
        readonly property int rows: Math.ceil(count / columns)

        // On the desktop the width sets the clock size and the height follows it,
        // so the widget always keeps the shape of its clocks.
        readonly property real diameter: {
            const fromWidth = (width - gap * (columns - 1)) / columns;
            if (!root.inPanel) {
                return Math.max(0, Math.floor(fromWidth));
            }
            const fromHeight = (height - gap * (rows - 1)) / rows;
            return Math.max(0, Math.floor(Math.min(fromWidth, fromHeight)));
        }

        // Text under each clock, dropped when the clocks are too small for it (and in panels).
        readonly property int wantedLines: (Plasmoid.configuration.showLabels ? 1 : 0)
                                         + (Plasmoid.configuration.showDigitalTime ? 1 : 0)
        readonly property int lines: !root.inPanel && diameter >= lineHeight * 2.5 ? wantedLines : 0
        readonly property real textHeight: lines > 0 ? Kirigami.Units.smallSpacing + lines * lineHeight : 0
        readonly property real fittedHeight: rows * (diameter + textHeight) + (rows - 1) * gap

        function textHeightFor(d) {
            return wantedLines > 0 && d >= lineHeight * 2.5 ? Kirigami.Units.smallSpacing + wantedLines * lineHeight : 0;
        }
        function diameterForWidth(w) {
            return Math.max(0, Math.floor((w - gap * (columns - 1)) / columns));
        }
        function widthForDiameter(d) {
            return columns * d + (columns - 1) * gap;
        }
        function heightForDiameter(d) {
            return rows * (d + textHeightFor(d)) + (rows - 1) * gap;
        }
        function heightForWidth(w) {
            return heightForDiameter(diameterForWidth(w));
        }
        function widthForHeight(h) {
            const perRow = (h - gap * (rows - 1)) / rows;
            // Try with the text under the clocks; without it if the clocks get too small for text.
            let d = perRow - (wantedLines > 0 ? Kirigami.Units.smallSpacing + wantedLines * lineHeight : 0);
            const textDropped = textHeightFor(d) === 0;
            if (textDropped) {
                d = perRow;
            }
            d = Math.max(Kirigami.Units.gridUnit * 2, Math.floor(d));
            if (textDropped && wantedLines > 0) {
                // Stay below the size where the text comes back, or it would not fit.
                d = Math.min(d, Math.ceil(lineHeight * 2.5) - 1);
            }
            return columns * d + (columns - 1) * gap;
        }

        Layout.minimumWidth: horizontalPanel ? count * height + (count - 1) * gap
                                             : columns * Kirigami.Units.gridUnit * 2 + (columns - 1) * gap
        Layout.preferredWidth: root.inPanel ? Layout.minimumWidth : columns * Kirigami.Units.gridUnit * 7
        // No height limits on the desktop: the resize handles respect minimums, which would
        // stop the widget from shrinking. The widget fits its own height instead (see above).
        Layout.minimumHeight: verticalPanel ? count * width + (count - 1) * gap
                            : root.inPanel ? 0 : Kirigami.Units.gridUnit * 2
        Layout.preferredHeight: root.inPanel ? Layout.minimumHeight : fittedHeight

        TextMetrics {
            id: textMetrics
            font: Kirigami.Theme.smallFont
            text: "Mg"
        }

        PlasmaComponents.Label {
            anchors.centerIn: parent
            visible: root.clocks.length === 0
            text: i18n("No time zones. Right-click and choose Configure.")
            wrapMode: Text.WordWrap
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
        }

        Grid {
            anchors.centerIn: parent
            columns: board.columns
            spacing: board.gap

            Repeater {
                model: root.clocks

                Column {
                    required property var modelData
                    readonly property var time: root.zoneTime(modelData.zone)

                    width: board.diameter
                    spacing: 0

                    // Created only once the zone's time is known, so the hands start in the
                    // right place instead of springing there from local time.
                    Loader {
                        id: clockLoader
                        readonly property var time: parent.time
                        width: board.diameter
                        height: board.diameter
                        active: time !== null
                        sourceComponent: AnalogClock {
                            hours: clockLoader.time ? clockLoader.time.getUTCHours() : 0
                            minutes: clockLoader.time ? clockLoader.time.getUTCMinutes() : 0
                            seconds: clockLoader.time ? clockLoader.time.getUTCSeconds() : 0
                            showSeconds: Plasmoid.configuration.showSeconds
                            isNight: hours < 6 || hours >= 18
                            faceMode: Plasmoid.configuration.faceMode
                        }
                    }

                    // Name and time. Over the bare wallpaper they look like the names of desktop
                    // icons (white with a soft shadow); on the widget background, plain theme text.
                    Item {
                        visible: board.lines > 0
                        width: parent.width
                        height: board.textHeight

                        Column {
                            anchors.bottom: parent.bottom
                            width: parent.width

                            PlasmaExtras.ShadowedLabel {
                                visible: Plasmoid.configuration.showLabels
                                width: parent.width
                                height: board.lineHeight
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                wrapMode: Text.NoWrap
                                maximumLineCount: 1
                                renderShadow: root.transparent
                                color: root.transparent ? "white" : Kirigami.Theme.textColor
                                font.family: Kirigami.Theme.smallFont.family
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                font.weight: Font.DemiBold
                                text: modelData.label || root.defaultLabel(modelData.zone)
                            }

                            PlasmaExtras.ShadowedLabel {
                                visible: Plasmoid.configuration.showDigitalTime
                                width: parent.width
                                height: board.lineHeight
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                wrapMode: Text.NoWrap
                                maximumLineCount: 1
                                renderShadow: root.transparent
                                color: root.transparent ? "white" : Kirigami.Theme.textColor
                                font: Kirigami.Theme.smallFont
                                opacity: 0.9
                                text: root.digitalText(modelData.zone)
                            }
                        }
                    }
                }
            }
        }
    }
}
