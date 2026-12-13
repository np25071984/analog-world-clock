/*
    SPDX-FileCopyrightText: 2026 Nikolai Poriadin
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import org.kde.plasma.plasma5support as P5Support

KCM.SimpleKCM {
    id: page

    readonly property int maxClocks: 12

    property var cfg_zones: []
    property var cfg_zonesDefault: []
    property alias cfg_arrangement: layoutCombo.currentIndex
    property int cfg_arrangementDefault
    property alias cfg_showSeconds: showSecondsBox.checked
    property alias cfg_faceMode: faceCombo.currentIndex
    property int cfg_faceModeDefault
    property bool cfg_showSecondsDefault
    property alias cfg_showLabels: showLabelsBox.checked
    property bool cfg_showLabelsDefault
    property alias cfg_showDigitalTime: showDigitalBox.checked
    property bool cfg_showDigitalTimeDefault

    // Every time zone id the system knows, plus "Local".
    P5Support.DataSource {
        id: timeSource
        engine: "time"
    }
    readonly property var allZones: {
        const list = timeSource.sources.filter(z => z !== "Local").sort();
        list.unshift("Local");
        return list;
    }

    function zoneOf(entry) {
        const sep = entry.indexOf("|");
        return sep < 0 ? entry : entry.slice(0, sep);
    }
    function labelOf(entry) {
        const sep = entry.indexOf("|");
        return sep < 0 ? "" : entry.slice(sep + 1);
    }
    function defaultLabel(zone) {
        return zone === "Local" ? i18n("Local time") : zone.split("/").pop().replace(/_/g, " ");
    }

    // Always assign a new array, so the change is noticed and saved.
    function addZone(zone) {
        if (cfg_zones.length >= maxClocks) {
            return;
        }
        cfg_zones = cfg_zones.concat([zone + "|"]);
    }
    function removeAt(i) {
        const list = cfg_zones.slice();
        list.splice(i, 1);
        cfg_zones = list;
    }
    function move(i, delta) {
        const j = i + delta;
        if (j < 0 || j >= cfg_zones.length) {
            return;
        }
        const list = cfg_zones.slice();
        const item = list[i];
        list[i] = list[j];
        list[j] = item;
        cfg_zones = list;
    }
    function setLabel(i, label) {
        if (labelOf(cfg_zones[i]) === label.trim()) {
            return;
        }
        const list = cfg_zones.slice();
        list[i] = zoneOf(list[i]) + "|" + label.trim();
        cfg_zones = list;
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        Kirigami.FormLayout {
            Layout.fillWidth: true

            QQC2.ComboBox {
                id: layoutCombo
                Kirigami.FormData.label: i18n("Arrangement:")
                model: [i18n("One row"), i18n("One column"), i18n("Grid")]
            }
            QQC2.ComboBox {
                id: faceCombo
                Kirigami.FormData.label: i18n("Clock face:")
                model: [i18n("Light by day, dark at night (18:00 to 06:00)"), i18n("Light"), i18n("Dark"),
                        i18n("Plasma theme, like the Analog Clock widget")]
            }
            QQC2.CheckBox {
                id: showLabelsBox
                Kirigami.FormData.label: i18n("Show:")
                text: i18n("City names")
            }
            QQC2.CheckBox {
                id: showDigitalBox
                text: i18n("Digital time under each clock")
            }
            QQC2.CheckBox {
                id: showSecondsBox
                text: i18n("Second hand")
            }
        }

        Kirigami.Heading {
            level: 4
            text: i18n("Clocks (%1 of %2)", page.cfg_zones.length, page.maxClocks)
        }

        QQC2.Label {
            visible: page.cfg_zones.length === 0
            text: i18n("No clocks yet. Add a time zone below.")
            opacity: 0.7
        }

        Repeater {
            model: page.cfg_zones

            RowLayout {
                required property int index
                required property string modelData
                Layout.fillWidth: true

                QQC2.Label {
                    text: page.zoneOf(parent.modelData)
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                    elide: Text.ElideRight
                }
                QQC2.TextField {
                    Layout.fillWidth: true
                    text: page.labelOf(parent.modelData)
                    placeholderText: page.defaultLabel(page.zoneOf(parent.modelData))
                    onEditingFinished: page.setLabel(parent.index, text)
                    QQC2.ToolTip.text: i18n("Name shown under the clock. Leave empty for the city name.")
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                }
                QQC2.ToolButton {
                    icon.name: "go-up"
                    enabled: parent.index > 0
                    onClicked: page.move(parent.index, -1)
                    display: QQC2.AbstractButton.IconOnly
                    text: i18n("Move left or up")
                    QQC2.ToolTip.text: text
                    QQC2.ToolTip.visible: hovered
                }
                QQC2.ToolButton {
                    icon.name: "go-down"
                    enabled: parent.index < page.cfg_zones.length - 1
                    onClicked: page.move(parent.index, 1)
                    display: QQC2.AbstractButton.IconOnly
                    text: i18n("Move right or down")
                    QQC2.ToolTip.text: text
                    QQC2.ToolTip.visible: hovered
                }
                QQC2.ToolButton {
                    icon.name: "edit-delete-remove"
                    onClicked: page.removeAt(parent.index)
                    display: QQC2.AbstractButton.IconOnly
                    text: i18n("Remove")
                    QQC2.ToolTip.text: text
                    QQC2.ToolTip.visible: hovered
                }
            }
        }

        Kirigami.Heading {
            level: 4
            text: i18n("Add a time zone")
        }

        Kirigami.SearchField {
            id: search
            Layout.fillWidth: true
            // Only filter the list; nothing is added until an Add button is pressed.
            autoAccept: false
            enabled: page.cfg_zones.length < page.maxClocks
            placeholderText: enabled ? i18n("Search, e.g. Tokyo or America/") : i18n("Limit of %1 clocks reached", page.maxClocks)
        }

        QQC2.ScrollView {
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 12
            visible: search.enabled

            ListView {
                id: results
                clip: true
                model: {
                    const q = search.text.trim().toLowerCase().replace(/ /g, "_");
                    const used = page.cfg_zones.map(page.zoneOf);
                    return page.allZones.filter(z => used.indexOf(z) < 0
                                                  && (q === "" || z.toLowerCase().indexOf(q) >= 0));
                }
                delegate: QQC2.ItemDelegate {
                    id: resultRow
                    required property string modelData
                    width: ListView.view.width
                    hoverEnabled: true
                    down: false
                    contentItem: RowLayout {
                        QQC2.Label {
                            Layout.fillWidth: true
                            text: resultRow.modelData === "Local"
                                ? i18n("Local (this computer's time zone)")
                                : resultRow.modelData.replace(/_/g, " ")
                            elide: Text.ElideRight
                        }
                        QQC2.Button {
                            text: i18n("Add")
                            icon.name: "list-add"
                            onClicked: page.addZone(resultRow.modelData)
                        }
                    }
                }

                QQC2.Label {
                    anchors.centerIn: parent
                    visible: results.count === 0
                    text: page.allZones.length <= 1 ? i18n("The list of time zones is not available.") : i18n("No matching time zones")
                    opacity: 0.7
                }
            }
        }
    }
}
