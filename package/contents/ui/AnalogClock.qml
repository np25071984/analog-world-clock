/*
    SPDX-FileCopyrightText: 2026 Nikolai Poriadin
    SPDX-License-Identifier: GPL-2.0-or-later

    Drawn the same way as Plasma's own Analog Clock widget: every part comes from
    the Plasma theme's "widgets/clock" image, so the clocks follow the user's theme.
*/

import QtQuick
import org.kde.ksvg as KSvg

Item {
    id: clock

    property int hours: 0
    property int minutes: 0
    property int seconds: 0
    property bool showSeconds: true
    property bool isNight: false
    // 0 = light by day, dark at night; 1 = light; 2 = dark; 3 = Plasma theme
    property int faceMode: 0

    readonly property string faceStyle: {
        switch (faceMode) {
        case 1: return "light";
        case 2: return "dark";
        case 3: return "theme";
        default: return isNight ? "dark" : "light";
        }
    }

    KSvg.Svg {
        id: clockSvg
        // The theme's image is painted in the Plasma theme's colours; ours have fixed colours.
        imagePath: clock.faceStyle === "theme"
            ? "widgets/clock"
            : decodeURIComponent(Qt.resolvedUrl("../images/clock-" + clock.faceStyle + ".svg").toString().replace(/^file:\/\//, ""))

        function estimateHorizontalHandShadowOffset() {
            let id = "hint-hands-shadow-offset-to-west";
            if (hasElement(id)) {
                return -elementSize(id).width;
            }
            id = "hint-hands-shadows-offset-to-east";
            if (hasElement(id)) {
                return elementSize(id).width;
            }
            return 0;
        }
        function estimateVerticalHandShadowOffset() {
            let id = "hint-hands-shadow-offset-to-north";
            if (hasElement(id)) {
                return -elementSize(id).height;
            }
            id = "hint-hands-shadow-offset-to-south";
            if (hasElement(id)) {
                return elementSize(id).height;
            }
            return 0;
        }

        property double naturalHorizontalHandShadowOffset: estimateHorizontalHandShadowOffset()
        property double naturalVerticalHandShadowOffset: estimateVerticalHandShadowOffset()
        onImagePathChanged: repaintNeeded()
        onRepaintNeeded: {
            naturalHorizontalHandShadowOffset = estimateHorizontalHandShadowOffset();
            naturalVerticalHandShadowOffset = estimateVerticalHandShadowOffset();
        }
    }

    KSvg.SvgItem {
        id: face
        anchors.centerIn: parent
        width: Math.min(parent.width, parent.height)
        height: width
        svg: clockSvg
        elementId: "ClockFace"
    }

    Item {
        id: hands
        anchors.fill: face

        readonly property double svgScale: face.naturalSize.width > 0 ? face.width / face.naturalSize.width : 1
        readonly property double shadowX: Math.round(clockSvg.naturalHorizontalHandShadowOffset * svgScale)
        readonly property double shadowY: Math.round(clockSvg.naturalVerticalHandShadowOffset * svgScale)

        readonly property double hourAngle: 180 + (clock.hours % 12) * 30 + clock.minutes / 2
        readonly property double minuteAngle: 180 + clock.minutes * 6
        readonly property double secondAngle: 180 + clock.seconds * 6

        Hand {
            elementId: "HourHandShadow"
            rotationCenterHintId: "hint-hourhandshadow-rotation-center-offset"
            horizontalRotationOffset: hands.shadowX
            verticalRotationOffset: hands.shadowY
            handRotation: hands.hourAngle
            svgScale: hands.svgScale
            svg: clockSvg
        }
        Hand {
            elementId: "HourHand"
            rotationCenterHintId: "hint-hourhand-rotation-center-offset"
            handRotation: hands.hourAngle
            svgScale: hands.svgScale
            svg: clockSvg
        }
        Hand {
            elementId: "MinuteHandShadow"
            rotationCenterHintId: "hint-minutehandshadow-rotation-center-offset"
            horizontalRotationOffset: hands.shadowX
            verticalRotationOffset: hands.shadowY
            handRotation: hands.minuteAngle
            svgScale: hands.svgScale
            svg: clockSvg
        }
        Hand {
            elementId: "MinuteHand"
            rotationCenterHintId: "hint-minutehand-rotation-center-offset"
            handRotation: hands.minuteAngle
            svgScale: hands.svgScale
            svg: clockSvg
        }
        Hand {
            visible: clock.showSeconds
            elementId: "SecondHandShadow"
            rotationCenterHintId: "hint-secondhandshadow-rotation-center-offset"
            horizontalRotationOffset: hands.shadowX
            verticalRotationOffset: hands.shadowY
            handRotation: hands.secondAngle
            svgScale: hands.svgScale
            svg: clockSvg
        }
        Hand {
            visible: clock.showSeconds
            elementId: "SecondHand"
            rotationCenterHintId: "hint-secondhand-rotation-center-offset"
            handRotation: hands.secondAngle
            svgScale: hands.svgScale
            svg: clockSvg
        }

        KSvg.SvgItem {
            anchors.centerIn: parent
            width: Math.round(naturalSize.width * hands.svgScale)
            height: Math.round(naturalSize.height * hands.svgScale)
            svg: clockSvg
            elementId: "HandCenterScrew"
            z: 1000
        }

        KSvg.SvgItem {
            anchors.fill: parent
            svg: clockSvg
            elementId: "Glass"
            z: 1001
        }
    }
}
