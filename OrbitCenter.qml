import QtQuick
import QtQuick.Layouts
import qs
import qs.reusables

// Restored centre of the calendar: the old dashed-orbit hourly weather ring
// around the clock (Serpantinum 2.5.0, before commit a4827d44 replaced it
// with the solar arc).
Item {
    id: root

    property int currentHour: 0
    property var weatherData: ({})
    property int weatherView: 0
    property color textAccent: ThemeBackend.text
    property real secondPulse: 1.0
    property bool active: true
    property real intro: 1.0
    property var plugin: null

    // Day-change transition driven by OrbitPanel (old weatherTransitionAnim).
    property real transitionSpin: 0.0
    property real transitionScale: 1.0
    property real transitionOpacity: 1.0
    property real transitionOffset: 0.0
    property real wheelSpin: 0.0

    readonly property bool wobble: plugin && typeof plugin.setting === "function" ? plugin.setting("wobble", true) : true
    readonly property bool spinOtherDays: plugin && typeof plugin.setting === "function" ? plugin.setting("spinOtherDays", true) : true

    readonly property var forecast: weatherData && weatherData.forecast ? weatherData.forecast : []
    readonly property var dayData: forecast[weatherView] || null
    readonly property var hourly: dayData && dayData.hourly ? dayData.hourly.slice(0, 8) : []

    readonly property int activeHourIndex: {
        if (weatherView !== 0 || !hourly || hourly.length === 0) return -1;
        let ch = root.currentHour;
        let bestIdx = -1;
        let minDiff = 999;
        for (let i = 0; i < hourly.length; i++) {
            let timeStr = hourly[i] && hourly[i].time ? hourly[i].time : "00:00";
            let parts = String(timeStr).trim().split(" ");
            let clockPart = parts.length > 1 && parts[0].indexOf("-") !== -1 ? parts[1] : parts[0];
            let h = parseInt(clockPart.split(":")[0], 10);
            if (isNaN(h)) h = 0;
            let diff = Math.abs(h - ch);
            if (diff < minDiff) {
                minDiff = diff;
                bestIdx = i;
            }
        }
        return bestIdx !== -1 ? bestIdx : 0;
    }

    readonly property real fitScale: Math.min(1, root.width / Scaler.s(680), root.height / Scaler.s(320))

    property real globalOrbitOffset: 0
    NumberAnimation on globalOrbitOffset {
        from: 0; to: -360; duration: 60000; loops: Animation.Infinite
        running: root.active && root.weatherView !== 0 && root.spinOtherDays
    }

    property real globalOscPhase: 0
    NumberAnimation on globalOscPhase {
        from: 0; to: Math.PI * 2; duration: 9000; loops: Animation.Infinite
        running: root.active && root.wobble
    }

    opacity: root.intro
    scale: (0.85 + 0.15 * root.intro) * root.fitScale
    transform: Translate { y: Scaler.s(25) * (1.0 - root.intro) }

    Item {
        id: stage
        anchors.centerIn: parent
        width: Scaler.s(680)
        height: Scaler.s(320)

        transform: [
            Translate {
                SequentialAnimation on y {
                    loops: Animation.Infinite
                    running: root.active && root.wobble
                    NumberAnimation { to: -Scaler.s(6); duration: 4500; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0; duration: 4500; easing.type: Easing.InOutSine }
                }
            },
            Rotation {
                axis { x: 1; y: 0; z: 0 }
                SequentialAnimation on angle {
                    loops: Animation.Infinite
                    running: root.active && root.wobble
                    NumberAnimation { to: 1.5; duration: 4800; easing.type: Easing.InOutSine }
                    NumberAnimation { to: -1.5; duration: 4800; easing.type: Easing.InOutSine }
                }
            },
            Rotation {
                axis { x: 0; y: 1; z: 0 }
                SequentialAnimation on angle {
                    loops: Animation.Infinite
                    running: root.active && root.wobble
                    NumberAnimation { to: 1.2; duration: 5500; easing.type: Easing.InOutSine }
                    NumberAnimation { to: -1.2; duration: 5500; easing.type: Easing.InOutSine }
                }
            },
            Rotation {
                axis { x: 0; y: 0; z: 1 }
                SequentialAnimation on angle {
                    loops: Animation.Infinite
                    running: root.active && root.wobble
                    NumberAnimation { to: 0.8; duration: 6200; easing.type: Easing.InOutSine }
                    NumberAnimation { to: -0.8; duration: 6200; easing.type: Easing.InOutSine }
                }
            }
        ]

        ShaderEffect {
            id: orbitCanvas
            z: -10
            anchors.fill: parent
            opacity: 0.35

            property vector2d itemSize: Qt.vector2d(width, height)
            property vector2d radii: Qt.vector2d(Scaler.s(268), Scaler.s(124))
            property vector2d dash: Qt.vector2d(Scaler.s(4), Scaler.s(12))
            property real lineWidth: Math.max(1, Scaler.s(2))
            property color color: Qt.alpha(root.textAccent, 0.45)

            fragmentShader: Qt.resolvedUrl("dashed_ellipse.frag.qsb")

            SequentialAnimation on scale {
                loops: Animation.Infinite
                running: root.active
                NumberAnimation { to: 1.012; duration: 4000; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 4000; easing.type: Easing.InOutSine }
            }

            Behavior on opacity { NumberAnimation { duration: 1500 } }
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 0
            z: 0
            scale: 0.98 + (0.02 * root.secondPulse)

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: DateTime.time
                font.family: ThemeBackend.fontFamily
                font.weight: Font.Black
                font.pixelSize: {
                    let baseSize = Scaler.s(84);
                    let len = (DateTime.time || "").length;
                    if (len <= 5) return baseSize;
                    let scaleFactor = Math.min(1.0, Math.pow(5 / len, 0.7));
                    return Math.round(Math.max(Scaler.s(36), baseSize * scaleFactor));
                }
                color: ThemeBackend.text
                style: Text.Outline
                styleColor: Qt.alpha(ThemeBackend.crust, 0.4)
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: DateTime.fullDate
                font.family: ThemeBackend.fontFamily
                font.weight: Font.Bold
                font.pixelSize: Scaler.s(16)
                color: ThemeBackend.subtext0
                opacity: 0.9
            }
        }

        Item {
            id: centerPoint
            anchors.centerIn: parent
            width: 1
            height: 1

            Item {
                anchors.fill: parent
                opacity: root.transitionOpacity
                scale: root.transitionScale
                transformOrigin: Item.Center
                transform: Translate { x: root.transitionOffset * 1.5 }

                Repeater {
                    id: hourRepeater
                    model: root.hourly

                    delegate: Item {
                        id: hourCard
                        required property int index
                        required property var modelData

                        property int mCount: hourRepeater.count
                        property bool isToday: root.weatherView === 0
                        property bool isHighlighted: isToday && index === root.activeHourIndex

                        property real rx: Scaler.s(268) * orbitCanvas.scale
                        property real ry: Scaler.s(124) * orbitCanvas.scale

                        property int relIdx: isToday ? (index - root.activeHourIndex) : index
                        property real targetAngleDeg: isToday ? (65 + (relIdx * 30)) : (index * (360 / Math.max(1, mCount)))
                        property real orbitOffset: (!isToday && root.spinOtherDays) ? root.globalOrbitOffset : 0
                        property real osc: (isToday && root.wobble) ? (Math.sin(root.globalOscPhase + index) * 2.5) : 0
                        property real rad: (targetAngleDeg + orbitOffset + osc + root.transitionSpin + root.wheelSpin) * (Math.PI / 180)

                        property real depthFactor: (Math.sin(rad) + 1.0) / 2.0

                        x: Math.cos(rad) * rx - width / 2
                        y: Math.sin(rad) * ry - height / 2
                        z: isHighlighted ? (Math.sin(rad) * Scaler.s(100) + 10) : (Math.sin(rad) * Scaler.s(100))

                        property real baseScale: isHighlighted ? (0.80 + 0.55 * depthFactor) : (0.68 + 0.42 * depthFactor)
                        property real hoverScale: hrMa.containsMouse && !isHighlighted ? 1.04 : 1.0
                        Behavior on hoverScale { NumberAnimation { duration: 150 } }

                        scale: baseScale * hoverScale
                        opacity: isHighlighted ? (0.75 + 0.25 * depthFactor) : (0.55 + 0.45 * depthFactor)

                        width: Scaler.s(52)
                        height: Scaler.s(86)

                        Rectangle {
                            anchors.fill: parent
                            radius: Math.min(Scaler.s(26), ThemeBackend.borderRadius * 1.75)
                            color: hourGlass.active ? "transparent" : (hourCard.isHighlighted ? root.textAccent : (hrMa.containsMouse ? Qt.lighter(ThemeBackend.surface0, 1.12) : ThemeBackend.surface0))

                            GlassFill {
                                id: hourGlass
                                anchors.fill: parent
                                radius: parent.radius
                                forceClear: true
                                tintColor: hourCard.isHighlighted ? root.textAccent : ThemeBackend.surface0
                                tintAmount: hourCard.isHighlighted ? 0.4 : 0.2
                                tintStrength: 1.0
                                press: hrMa.pressed ? 0.8 : (hrMa.containsMouse ? 0.25 : 0)
                                Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                            }

                            Behavior on color { ColorAnimation { duration: 150 } }

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: Scaler.s(3)

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: hourCard.modelData ? hourCard.modelData.time : ""
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: Font.Bold
                                    font.pixelSize: Scaler.s(11.5)
                                    color: (hourCard.isHighlighted && !hourGlass.active) ? ThemeBackend.base : (hrMa.containsMouse || hourCard.isHighlighted ? ThemeBackend.text : ThemeBackend.overlay1)
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: hourCard.modelData ? (hourCard.modelData.icon || (root.dayData ? root.dayData.icon : "")) : ""
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: Scaler.s(16.5)
                                    color: (hourCard.isHighlighted && !hourGlass.active) ? ThemeBackend.base : (hourCard.modelData ? (hourCard.modelData.hex || ThemeBackend.text) : ThemeBackend.text)
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: hourCard.modelData ? (hourCard.modelData.temp + "°") : ""
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: Font.Black
                                    font.pixelSize: Scaler.s(12.5)
                                    color: (hourCard.isHighlighted && !hourGlass.active) ? ThemeBackend.base : ThemeBackend.text
                                }
                            }
                        }
                        MouseArea { id: hrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor }
                    }
                }
            }
        }
    }
}
