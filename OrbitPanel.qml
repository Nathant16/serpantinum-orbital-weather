import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs
import qs.reusables
import qs.calendar
import qs.bar.faces.christmas

Item {
    id: window
    visible: false
    focus: true

    property bool _destroyed: false
    Component.onDestruction: _destroyed = true

    function s(val) {
        return Scaler.s(val);
    }

    property bool vertical: false
    property var plugin: null
    property bool interactive: true

    implicitWidth: vertical ? window.s(380) : window.s(1280)
    implicitHeight: vertical ? window.s(980) : window.s(420)

    readonly property real panelRadius: Math.min(ThemeBackend.borderRadius, window.s(28))
    readonly property real calendarCardRadius: Math.min(ThemeBackend.borderRadius, window.s(26))
    readonly property real calendarNavRadius: Math.max(window.s(8), calendarCardRadius - window.s(12))
    property color backgroundColor: Qt.alpha(ThemeBackend.base, ThemeBackend.elementOpacity)
    property real cornerTopLeft: panelRadius
    property real cornerTopRight: panelRadius
    property real cornerBottomLeft: panelRadius
    property real cornerBottomRight: panelRadius

    // Vertical panels on 900px-tall screens (including 1440p at scale 1.6) have
    // less room than the 980px design. Shrink the central ring and the gaps to
    // fit, and let the panel scroll if the screen is even shorter.
    readonly property bool compactVertical: window.vertical && window.height < window.s(982)
    readonly property real bodyMargin: window.vertical ? (window.compactVertical ? window.s(14) : window.s(20)) : window.s(28)
    readonly property real bodyRowSpacing: window.vertical ? (window.compactVertical ? window.s(10) : window.s(16)) : window.s(16)
    readonly property real calendarRowHeight: window.s(290)
    readonly property real weatherRowHeight: window.s(330)
    readonly property real hubMinHeight: window.s(170)
    readonly property real hubHeight: {
        if (!window.vertical) return -1;
        let fixed = 2 * window.bodyMargin + 2 * window.bodyRowSpacing + window.weatherRowHeight + window.calendarRowHeight;
        return Math.max(window.hubMinHeight, Math.min(window.s(290), window.height - fixed));
    }
    readonly property real verticalContentHeight: {
        if (!window.vertical) return window.height;
        let needed = window.hubHeight + window.weatherRowHeight + window.calendarRowHeight + 2 * window.bodyMargin + 2 * window.bodyRowSpacing;
        return Math.max(window.height, needed);
    }
    readonly property bool wheelScrollsBody: window.vertical && window.verticalContentHeight > window.height + 0.5

    Shortcut {
        sequence: "Left"
        enabled: window.visible && window.interactive
        onActivated: {
            if (bodyLoader.item && bodyLoader.item.calendarHovered) {
                window.setMonthOffset(window.targetMonthOffset - 1);
            } else {
                window.setWeatherView(window.targetWeatherView - 1);
            }
        }
    }

    Shortcut {
        sequence: "Right"
        enabled: window.visible && window.interactive
        onActivated: {
            if (bodyLoader.item && bodyLoader.item.calendarHovered) {
                window.setMonthOffset(window.targetMonthOffset + 1);
            } else {
                window.setWeatherView(window.targetWeatherView + 1);
            }
        }
    }

    property int currentHour: DateTime.now.getHours()
    property int currentMinute: DateTime.now.getMinutes()
    property int gridDay: -1
    property int todayCellIndex: -1

    function syncClockParts() {
        let n = DateTime.now;
        let h = n.getHours();
        let m = n.getMinutes();
        if (h !== window.currentHour) window.currentHour = h;
        if (m !== window.currentMinute) window.currentMinute = m;
    }

    readonly property color timeAccent: {
        let h = window.currentHour;
        if (h >= 5 && h < 12) return ThemeBackend.yellow;
        if (h >= 12 && h < 17) return ThemeBackend.teal;
        if (h >= 17 && h < 21) return ThemeBackend.pink;
        return ThemeBackend.mauve;
    }

    readonly property color timeColor: {
        let h = window.currentHour;
        if (h >= 5 && h < 12) return ThemeBackend.peach;
        if (h >= 12 && h < 17) return ThemeBackend.sapphire;
        if (h >= 17 && h < 21) return ThemeBackend.mauve;
        return ThemeBackend.blue;
    }

    readonly property color textAccent: Qt.tint(window.timeAccent, Qt.alpha(ThemeBackend.text, 0.35))

    property bool startupComplete: false
    property real introAmbient: 0
    property real introClock: 0
    property real introCalendar: 0
    property real introWeather: 0

    function resetState() {
        introAnim.stop();
        dayFadeAnim.stop();
        calendarTransitionAnim.stop();
        pulseReset.stop();
        secondPulse = 1.0;
        startupComplete = false;
        introAmbient = 0;
        introClock = 0;
        introCalendar = 0;
        introWeather = 0;
        weatherView = targetWeatherView;
        dayOpacity = 1.0;
        dayOffset = 0.0;
        orbitSpin = 0.0;
        orbitTransitionScale = 1.0;
        orbitTransitionOpacity = 1.0;
        orbitTransitionOffset = 0.0;
        calendarContentOpacity = 1.0;
        calendarContentOffset = 0.0;
        wheelMotionTimer.stop();
        wheelIdleTimer.stop();
        wheelSpin = 0.0;
        wheelSpinTarget = 0.0;
        wheelVelocity = 0.0;
        wheelReturning = false;
    }

    function restartOpen() {
        resetState();
        syncClockParts();
        forceActiveFocus();
        window.gridDay = DateTime.now.getDate();
        updateCalendarGrid();
        introAnim.restart();
    }

    onVisibleChanged: {
        if (visible) {
            restartOpen();
        } else {
            resetState();
            Qt.callLater(function() {
                if (!window._destroyed && !window.visible) gc();
            });
        }
    }

    SequentialAnimation {
        id: introAnim

        ParallelAnimation {
            SequentialAnimation {
                PauseAnimation { duration: 150 }
                NumberAnimation { target: window; property: "introAmbient"; from: 0; to: 1.0; duration: 1000; easing.type: Easing.OutSine }
            }

            SequentialAnimation {
                PauseAnimation { duration: 60 }
                NumberAnimation { target: window; property: "introClock"; from: 0; to: 1.0; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
            }

            SequentialAnimation {
                PauseAnimation { duration: 120 }
                NumberAnimation { target: window; property: "introCalendar"; from: 0; to: 1.0; duration: 460; easing.type: Easing.OutQuint }
            }

            SequentialAnimation {
                PauseAnimation { duration: 120 }
                NumberAnimation { target: window; property: "introWeather"; from: 0; to: 1.0; duration: 460; easing.type: Easing.OutQuint }
            }
        }
        ScriptAction { script: window.startupComplete = true }
    }

    property real secondPulse: 1.0
    NumberAnimation on secondPulse {
        id: pulseReset
        to: 1.0; duration: 600; easing.type: Easing.OutQuint; running: false
    }

    Connections {
        target: DateTime
        enabled: window.visible
        function onNowChanged() {
            window.syncClockParts();
            window.secondPulse = 1.02;
            pulseReset.start();

            let day = DateTime.now.getDate();
            if (day !== window.gridDay) {
                window.gridDay = day;
                window.updateCalendarGrid();
                window.animateDayRollover();
            }
        }
    }

    readonly property var wx: window.plugin && window.plugin.weather ? window.plugin.weather : null
    readonly property var weatherData: window.wx && window.wx.data ? window.wx.data : ({})
    readonly property var forecastList: weatherData && weatherData.forecast ? weatherData.forecast : []
    readonly property bool offline: window.wx === null || !!(weatherData && weatherData.offline)
    readonly property string weatherUnitSym: (weatherData && weatherData.unit_sym) ? weatherData.unit_sym : "°C"
    readonly property string weatherUnit: (weatherData && weatherData.unit) ? weatherData.unit : "metric"

    property int weatherView: 0
    property int targetWeatherView: 0
    property real dayOpacity: 1.0
    property real dayOffset: 0.0
    property int dayAnimDirection: 1

    // Orbital day-change transition (restored from the 2.5.0 calendar).
    property real orbitSpin: 0.0
    property real orbitTransitionScale: 1.0
    property real orbitTransitionOpacity: 1.0
    property real orbitTransitionOffset: 0.0

    // Mouse-wheel rotation: wheel impulses feed a critically damped spring so
    // the ring eases in smoothly without per-notch steps, then glides back to
    // its original position slowly and without a velocity jump.
    property real wheelSpin: 0.0
    property real wheelSpinTarget: 0.0
    property real wheelVelocity: 0.0
    property bool wheelReturning: false
    property real wheelLastTick: 0
    readonly property real wheelFollowOmega: 6.5
    readonly property real wheelReturnOmega: 2.8

    Timer {
        id: wheelMotionTimer
        interval: 16
        repeat: true
        running: false
        onTriggered: window.stepWheelMotion()
    }

    Timer {
        id: wheelIdleTimer
        interval: 440
        repeat: false
        onTriggered: window.beginWheelReturn()
    }

    function startWheelMotion() {
        if (wheelMotionTimer.running) return;
        window.wheelLastTick = Date.now();
        wheelMotionTimer.start();
    }

    function stepWheelMotion() {
        let now = Date.now();
        let dt = Math.max(0.001, Math.min(0.05, (now - window.wheelLastTick) / 1000));
        window.wheelLastTick = now;
        let omega = window.wheelReturning ? window.wheelReturnOmega : window.wheelFollowOmega;
        let diff = window.wheelSpinTarget - window.wheelSpin;
        let accel = omega * omega * diff - 2.0 * omega * window.wheelVelocity;
        window.wheelVelocity += accel * dt;
        window.wheelSpin += window.wheelVelocity * dt;

        if (window.wheelReturning) {
            if (Math.abs(window.wheelSpin) < 0.02 && Math.abs(window.wheelVelocity) < 0.2) {
                window.wheelSpin = 0.0;
                window.wheelVelocity = 0.0;
                window.wheelSpinTarget = 0.0;
                window.wheelReturning = false;
                wheelMotionTimer.stop();
            }
        } else if (Math.abs(window.wheelSpinTarget - window.wheelSpin) < 0.02 && Math.abs(window.wheelVelocity) < 0.2) {
            window.wheelSpin = window.wheelSpinTarget;
            window.wheelVelocity = 0.0;
            wheelMotionTimer.stop();
        }
    }

    function pushWheelSpin(delta) {
        if (!window.visible) return;
        let step = (Number(delta) || 0) / 120.0 * 16.0;
        if (step === 0) return;
        wheelIdleTimer.stop();
        if (window.wheelReturning) {
            window.wheelReturning = false;
            window.wheelSpinTarget = window.wheelSpin;
        } else if (!wheelMotionTimer.running) {
            window.wheelSpinTarget = window.wheelSpin;
            window.wheelVelocity = 0.0;
        }
        window.wheelSpinTarget += step;
        window.startWheelMotion();
        wheelIdleTimer.restart();
    }

    function beginWheelReturn() {
        if (Math.abs(window.wheelSpin) < 0.05 && Math.abs(window.wheelVelocity) < 0.2) {
            window.wheelSpin = 0.0;
            window.wheelVelocity = 0.0;
            window.wheelSpinTarget = 0.0;
            window.wheelReturning = false;
            wheelMotionTimer.stop();
            return;
        }
        window.wheelReturning = true;
        window.wheelSpinTarget = 0.0;
        window.startWheelMotion();
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        z: 500
        enabled: window.visible && window.interactive && !window.wheelScrollsBody
        onWheel: function(wheel) {
            let delta = wheel.angleDelta ? wheel.angleDelta.y : 0;
            if (delta === 0 && wheel.pixelDelta) delta = wheel.pixelDelta.y * 2;
            if (delta === 0) return;
            window.pushWheelSpin(delta);
            wheel.accepted = true;
        }
    }

    readonly property string heroIcon: {
        if (!window.weatherData) return "";
        if (window.weatherView === 0 && window.weatherData.current_icon) return window.weatherData.current_icon;
        return window.dayData ? window.dayData.icon : "";
    }

    readonly property color heroHex: {
        if (!window.weatherData) return ThemeBackend.mauve;
        if (window.weatherView === 0 && window.weatherData.current_hex) return window.weatherData.current_hex;
        return window.dayData && window.dayData.hex ? window.dayData.hex : ThemeBackend.mauve;
    }

    readonly property var dayData: forecastList[weatherView] || null
    readonly property var targetDayData: forecastList[targetWeatherView] || null
    readonly property var todayData: forecastList[0] || null

    property real targetTemp: {
        if (!window.weatherData || window.offline) return 0;
        if (window.targetWeatherView === 0 && window.weatherData.current_temp !== undefined) {
            return Number(window.weatherData.current_temp);
        }
        if (window.targetDayData) return Number(window.targetDayData.max);
        return 0;
    }

    property real displayedTemp: targetTemp

    Behavior on displayedTemp {
        enabled: window.visible
        NumberAnimation {
            id: tempAnim
            duration: 800
            easing.type: Easing.OutQuart
        }
    }

    property bool isTempAnimating: tempAnim.running
    property color tempGlowColor: {
        if (!isTempAnimating || !window.startupComplete) return ThemeBackend.text;
        if (window.targetTemp > window.displayedTemp) return ThemeBackend.red;
        if (window.targetTemp < window.displayedTemp) return ThemeBackend.blue;
        return ThemeBackend.text;
    }

    readonly property string cityName: {
        if (window.plugin && window.plugin.location && window.plugin.location.city) return window.plugin.location.city;
        if (window.weatherData && window.weatherData.city) return window.weatherData.city;
        return "";
    }

    readonly property int hourCount: window.vertical ? 6 : 8

    readonly property var stripDays: window.forecastList.slice(0, 5)
    readonly property var stripSlots: {
        let out = [];
        let days = window.stripDays;
        for (let i = 0; i < days.length; i++) {
            let hr = days[i].hourly;
            if (!hr) continue;
            let lim = Math.min(8, hr.length);
            for (let j = 0; j < lim; j++) out.push(hr[j]);
        }
        return out;
    }
    readonly property var stripDayStarts: {
        let starts = [];
        let n = 0;
        let days = window.stripDays;
        for (let i = 0; i < days.length; i++) {
            starts.push(n);
            n += Math.min(8, (days[i].hourly || []).length);
        }
        return starts;
    }
    readonly property int liveHourIndex: {
        let day0 = window.stripDays.length > 0 && window.stripDays[0].hourly ? window.stripDays[0].hourly : null;
        if (!day0 || day0.length === 0) return -1;
        let lim = Math.min(8, day0.length);
        let ch = window.currentHour;
        let bestIdx = 0;
        let minDiff = 999;
        for (let i = 0; i < lim; i++) {
            let c = window.parseClock(day0[i].time);
            let diff = Math.abs((c ? c.h : 0) - ch);
            if (diff < minDiff) {
                minDiff = diff;
                bestIdx = i;
            }
        }
        return bestIdx;
    }
    readonly property int stripStart: {
        let t = window.targetWeatherView;
        let base = window.stripDayStarts[t] !== undefined ? window.stripDayStarts[t] : 0;
        let start = t === 0 ? Math.max(0, window.liveHourIndex - 1) : base;
        return Math.max(0, Math.min(start, window.stripSlots.length - window.hourCount));
    }

    property real stripPos: stripStart
    Behavior on stripPos {
        enabled: window.visible
        NumberAnimation { duration: 650; easing.type: Easing.OutCubic }
    }
    onStripPosChanged: {
        if (ThemeBackend.liquidGlass && bodyLoader.item) bodyLoader.item.pokeGlass();
    }
    readonly property real focusStrength: Math.max(0, Math.min(1, 1 - window.stripPos / Math.max(1, window.stripDayStarts[1] || 8)))
    readonly property real stripSpin: Math.max(-28, Math.min(28, (window.stripStart - window.stripPos) * 9))

    function parseClock(str) {
        if (!str) return null;
        let clockPart = String(str).trim().split(" ");
        clockPart = clockPart.length > 1 && clockPart[0].indexOf("-") !== -1 ? clockPart[1] : clockPart[0];
        let p = clockPart.split(":");
        let h = parseInt(p[0]);
        let m = parseInt(p[1] || "0");
        if (isNaN(h) || isNaN(m)) return null;
        return { h: h, m: m };
    }

    function fmtClock(str) {
        let c = window.parseClock(str);
        if (!c) return "";
        return DateTime.format(DateTime.timeFormat.replace(/[:.]s{1,2}/, ""), new Date(2000, 0, 1, c.h, c.m));
    }

    function clockMinutes(str) {
        let c = window.parseClock(str);
        return c ? c.h * 60 + c.m : -1;
    }

    readonly property real sunriseMin: window.todayData ? window.clockMinutes(window.todayData.sunrise) : -1
    readonly property real sunsetMin: window.todayData ? window.clockMinutes(window.todayData.sunset) : -1
    readonly property bool hasSun: !window.offline && sunriseMin >= 0 && sunsetMin > sunriseMin

    readonly property real rangeMin: {
        let v = Infinity;
        for (let i = 0; i < window.forecastList.length; i++) {
            let n = Number(window.forecastList[i].min);
            if (!isNaN(n) && n < v) v = n;
        }
        return v;
    }

    readonly property real rangeMax: {
        let v = -Infinity;
        for (let i = 0; i < window.forecastList.length; i++) {
            let n = Number(window.forecastList[i].max);
            if (!isNaN(n) && n > v) v = n;
        }
        return v;
    }

    SequentialAnimation {
        id: dayFadeAnim
        ParallelAnimation {
            NumberAnimation { target: window; property: "dayOpacity"; to: 0.0; duration: 250; easing.type: Easing.InSine }
            NumberAnimation { target: window; property: "dayOffset"; to: -window.s(24) * window.dayAnimDirection; duration: 250; easing.type: Easing.InSine }
            NumberAnimation { target: window; property: "orbitTransitionOpacity"; to: 0.0; duration: 250; easing.type: Easing.InSine }
            NumberAnimation { target: window; property: "orbitTransitionOffset"; to: -window.s(40) * window.dayAnimDirection; duration: 250; easing.type: Easing.InSine }
            NumberAnimation { target: window; property: "orbitSpin"; to: 180 * window.dayAnimDirection; duration: 250; easing.type: Easing.InBack }
            NumberAnimation { target: window; property: "orbitTransitionScale"; to: 0.8; duration: 250; easing.type: Easing.InCubic }
        }
        ScriptAction {
            script: {
                window.weatherView = window.targetWeatherView;
                window.dayOffset = window.s(24) * window.dayAnimDirection;
                window.orbitTransitionOffset = window.s(40) * window.dayAnimDirection;
                window.orbitSpin = -180 * window.dayAnimDirection;
            }
        }
        ParallelAnimation {
            NumberAnimation { target: window; property: "dayOpacity"; to: 1.0; duration: 320; easing.type: Easing.OutQuart }
            NumberAnimation { target: window; property: "dayOffset"; to: 0.0; duration: 320; easing.type: Easing.OutQuart }
            NumberAnimation { target: window; property: "orbitTransitionOpacity"; to: 1.0; duration: 400; easing.type: Easing.OutQuart }
            NumberAnimation { target: window; property: "orbitTransitionOffset"; to: 0.0; duration: 400; easing.type: Easing.OutQuart }
            NumberAnimation { target: window; property: "orbitSpin"; to: 0.0; duration: 600; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
            NumberAnimation { target: window; property: "orbitTransitionScale"; to: 1.0; duration: 500; easing.type: Easing.OutBack }
        }
    }

    function beginWeatherTransition(idx, direction) {
        if (dayFadeAnim.running) {
            dayFadeAnim.stop();
            window.weatherView = window.targetWeatherView;
            window.dayOpacity = 1.0;
            window.dayOffset = 0.0;
            window.orbitSpin = 0.0;
            window.orbitTransitionScale = 1.0;
            window.orbitTransitionOpacity = 1.0;
            window.orbitTransitionOffset = 0.0;
        }

        window.dayAnimDirection = direction;
        window.targetWeatherView = idx;
        dayFadeAnim.start();
    }

    function setWeatherView(idx) {
        if (idx < 0 || idx > 4 || idx >= window.forecastList.length) return;
        if (idx === window.targetWeatherView) return;
        window.beginWeatherTransition(idx, idx > window.weatherView ? 1 : -1);
    }

    function animateDayRollover() {
        if (window.targetWeatherView !== 0 && window.forecastList.length > 0) {
            window.setWeatherView(0);
        } else {
            window.beginWeatherTransition(0, 1);
        }
    }

    property int monthOffset: 0
    property int targetMonthOffset: 0
    property string targetMonthName: ""
    ListModel { id: calendarModel }

    property real calendarContentOpacity: 1.0
    property real calendarContentOffset: 0.0
    property int calendarAnimDirection: 1

    SequentialAnimation {
        id: calendarTransitionAnim
        ParallelAnimation {
            NumberAnimation { target: window; property: "calendarContentOpacity"; to: 0.0; duration: 250; easing.type: Easing.InSine }
            NumberAnimation { target: window; property: "calendarContentOffset"; to: -window.s(20) * calendarAnimDirection; duration: 250; easing.type: Easing.InSine }
        }
        ScriptAction {
            script: {
                window.monthOffset = window.targetMonthOffset;
                window.calendarContentOffset = window.s(20) * calendarAnimDirection;
            }
        }
        ParallelAnimation {
            NumberAnimation { target: window; property: "calendarContentOpacity"; to: 1.0; duration: 400; easing.type: Easing.OutQuart }
            NumberAnimation { target: window; property: "calendarContentOffset"; to: 0.0; duration: 400; easing.type: Easing.OutQuart }
        }
    }

    function setMonthOffset(newOffset) {
        if (newOffset === window.targetMonthOffset) return;

        if (calendarTransitionAnim.running) {
            calendarTransitionAnim.stop();
            window.monthOffset = window.targetMonthOffset;
            window.calendarContentOpacity = 1.0;
            window.calendarContentOffset = 0.0;
        }

        window.calendarAnimDirection = newOffset > window.targetMonthOffset ? 1 : -1;
        window.targetMonthOffset = newOffset;
        calendarTransitionAnim.start();
    }

    function updateCalendarGrid() {
        let d = new Date(DateTime.now.getTime());
        d.setDate(1);
        d.setMonth(d.getMonth() + window.monthOffset);

        let targetMonth = d.getMonth();
        let targetYear = d.getFullYear();

        let actualToday = new Date();
        let isRealCurrentMonth = (actualToday.getMonth() === targetMonth && actualToday.getFullYear() === targetYear);
        let todayDate = actualToday.getDate();

        let monthLoc = Qt.locale(I18n.qtLocaleName);
        let monthName = monthLoc.standaloneMonthName(d.getMonth(), Locale.LongFormat);
        window.targetMonthName = monthName.charAt(0).toUpperCase() + monthName.slice(1) + " " + d.getFullYear();

        let firstDay = new Date(targetYear, targetMonth, 1).getDay();
        firstDay = (firstDay === 0) ? 6 : firstDay - 1;

        let daysInMonth = new Date(targetYear, targetMonth + 1, 0).getDate();
        let daysInPrevMonth = new Date(targetYear, targetMonth, 0).getDate();

        let cells = [];
        let todayIdx = -1;
        for (let i = firstDay - 1; i >= 0; i--) {
            cells.push({ dayNum: (daysInPrevMonth - i).toString(), isCurrentMonth: false, isToday: false });
        }
        for (let i = 1; i <= daysInMonth; i++) {
            let isT = isRealCurrentMonth && i === todayDate;
            if (isT) todayIdx = cells.length;
            cells.push({ dayNum: i.toString(), isCurrentMonth: true, isToday: isT });
        }
        let remaining = 42 - cells.length;
        for (let i = 1; i <= remaining; i++) {
            cells.push({ dayNum: i.toString(), isCurrentMonth: false, isToday: false });
        }

        if (window.todayCellIndex !== todayIdx) window.todayCellIndex = todayIdx;

        if (calendarModel.count !== cells.length) {
            calendarModel.clear();
            for (let i = 0; i < cells.length; i++) calendarModel.append(cells[i]);
            return;
        }
        for (let i = 0; i < cells.length; i++) {
            let c = cells[i];
            let cur = calendarModel.get(i);
            if (cur.dayNum !== c.dayNum) calendarModel.setProperty(i, "dayNum", c.dayNum);
            if (cur.isCurrentMonth !== c.isCurrentMonth) calendarModel.setProperty(i, "isCurrentMonth", c.isCurrentMonth);
            if (cur.isToday !== c.isToday) calendarModel.setProperty(i, "isToday", c.isToday);
        }
    }

    onMonthOffsetChanged: updateCalendarGrid()

    Component.onCompleted: {
        if (visible) {
            restartOpen();
        }
    }

    Loader {
        id: bodyLoader
        anchors.fill: parent
        active: window.visible
        sourceComponent: bodyComp
    }

    Component {
        id: bodyComp

        Rectangle {
            id: bodyRoot
            readonly property bool calendarHovered: calHover.hovered
            readonly property int dayFontSize: window.s(11.5)
            function pokeGlass() {
                if (calendarGlass.backdrop) calendarGlass.backdrop.pokeTrack();
            }
            radius: window.panelRadius
            topLeftRadius: window.cornerTopLeft
            topRightRadius: window.cornerTopRight
            bottomLeftRadius: window.cornerBottomLeft
            bottomRightRadius: window.cornerBottomRight
            color: window.backgroundColor
            clip: true

            // Floating background blobs and large faint weather glyph, following
            // the Selion-dots calendar ambient effect. The drift properties start
            // at their path origins and the animations omit `from`, so opening
            // the panel never causes a visible jump.
            Rectangle {
                id: ambientBlobA
                width: parent.width * 0.5; height: width; radius: width / 2
                x: parent.width * 0.75 - width / 2
                y: parent.height * 0.3 - height / 2
                opacity: 0.016 * window.introAmbient
                visible: opacity > 0
                color: window.heroHex
                Behavior on color { ColorAnimation { duration: 1000 } }
                property real driftX: window.s(350)
                property real driftY: 0

                transform: Translate { x: ambientBlobA.driftX; y: ambientBlobA.driftY }

                SequentialAnimation {
                    running: window.visible
                    loops: Animation.Infinite
                    NumberAnimation { target: ambientBlobA; property: "driftX"; to: -window.s(350); duration: 30000; easing.type: Easing.InOutSine }
                    NumberAnimation { target: ambientBlobA; property: "driftX"; to: window.s(350); duration: 30000; easing.type: Easing.InOutSine }
                }
                SequentialAnimation {
                    running: window.visible
                    loops: Animation.Infinite
                    NumberAnimation { target: ambientBlobA; property: "driftY"; to: window.s(200); duration: 15000; easing.type: Easing.OutSine }
                    NumberAnimation { target: ambientBlobA; property: "driftY"; to: -window.s(200); duration: 30000; easing.type: Easing.InOutSine }
                    NumberAnimation { target: ambientBlobA; property: "driftY"; to: 0; duration: 15000; easing.type: Easing.InSine }
                }
            }

            Rectangle {
                id: ambientBlobB
                width: parent.width * 0.6; height: width; radius: width / 2
                x: parent.width * 0.25 - width / 2
                y: parent.height * 0.7 - height / 2
                opacity: 0.013 * window.introAmbient
                visible: opacity > 0
                color: window.timeColor
                Behavior on color { ColorAnimation { duration: 1000 } }
                property real driftX: 0
                property real driftY: -window.s(250)

                transform: Translate { x: ambientBlobB.driftX; y: ambientBlobB.driftY }

                SequentialAnimation {
                    running: window.visible
                    loops: Animation.Infinite
                    NumberAnimation { target: ambientBlobB; property: "driftX"; to: -window.s(300); duration: 18750; easing.type: Easing.OutSine }
                    NumberAnimation { target: ambientBlobB; property: "driftX"; to: window.s(300); duration: 37500; easing.type: Easing.InOutSine }
                    NumberAnimation { target: ambientBlobB; property: "driftX"; to: 0; duration: 18750; easing.type: Easing.InSine }
                }
                SequentialAnimation {
                    running: window.visible
                    loops: Animation.Infinite
                    NumberAnimation { target: ambientBlobB; property: "driftY"; to: window.s(250); duration: 37500; easing.type: Easing.InOutSine }
                    NumberAnimation { target: ambientBlobB; property: "driftY"; to: -window.s(250); duration: 37500; easing.type: Easing.InOutSine }
                }
            }

            Rectangle {
                id: ambientBlobC
                width: parent.width * 0.45; height: width; radius: width / 2
                x: parent.width * 0.5 - width / 2
                y: parent.height * 0.5 - height / 2
                opacity: 0.0095 * window.introAmbient
                visible: opacity > 0
                color: window.timeAccent
                Behavior on color { ColorAnimation { duration: 1000 } }
                property real driftX: window.s(400)
                property real driftY: 0

                transform: Translate { x: ambientBlobC.driftX; y: ambientBlobC.driftY }

                SequentialAnimation {
                    running: window.visible
                    loops: Animation.Infinite
                    NumberAnimation { target: ambientBlobC; property: "driftX"; to: -window.s(400); duration: 25000; easing.type: Easing.InOutSine }
                    NumberAnimation { target: ambientBlobC; property: "driftX"; to: window.s(400); duration: 25000; easing.type: Easing.InOutSine }
                }
                SequentialAnimation {
                    running: window.visible
                    loops: Animation.Infinite
                    NumberAnimation { target: ambientBlobC; property: "driftY"; to: -window.s(350); duration: 12500; easing.type: Easing.OutSine }
                    NumberAnimation { target: ambientBlobC; property: "driftY"; to: window.s(350); duration: 25000; easing.type: Easing.InOutSine }
                    NumberAnimation { target: ambientBlobC; property: "driftY"; to: 0; duration: 12500; easing.type: Easing.InSine }
                }
            }

            Item {
                anchors.centerIn: parent
                z: 0
                opacity: window.introAmbient * window.dayOpacity

                Text {
                    anchors.centerIn: parent
                    text: window.heroIcon
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: window.s(520)
                    color: window.heroHex
                    Behavior on color { ColorAnimation { duration: 1500 } }

                    opacity: 0.020
                    SequentialAnimation on opacity {
                        loops: Animation.Infinite
                        running: window.visible
                        NumberAnimation { from: 0.020; to: 0.024; duration: 5625; easing.type: Easing.OutSine }
                        NumberAnimation { from: 0.024; to: 0.016; duration: 11250; easing.type: Easing.InOutSine }
                        NumberAnimation { from: 0.016; to: 0.020; duration: 5625; easing.type: Easing.InSine }
                    }

                    transform: [
                        Translate {
                            SequentialAnimation on y {
                                loops: Animation.Infinite
                                running: window.visible
                                NumberAnimation { to: -window.s(8); duration: 6000; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 0; duration: 6000; easing.type: Easing.InOutSine }
                            }
                        },
                        Translate { x: window.dayOffset * 2 }
                    ]
                }
            }

            Loader {
                z: 0
                anchors.fill: parent
                active: Festive.decorations
                sourceComponent: Component {
                    CalendarChristmasUnder {
                        popup: window
                    }
                }
            }

            Component {
                id: calDayPlainDelegate
                Rectangle {
                    id: dayCell
                    readonly property bool todayCell: isToday
                    readonly property bool hovered: dayHover.hovered
                    readonly property color accentColor: isToday ? (Festive.decorations ? Festive.red : window.textAccent) : "transparent"
                    readonly property color displayTextColor: isToday ? (Festive.decorations ? Festive.cream : ThemeBackend.base) : (isCurrentMonth ? ThemeBackend.text : ThemeBackend.surface0)
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 1
                    z: todayCell && Festive.decorations ? 2 : 0
                    radius: window.s(5)
                    clip: true
                    color: hovered ? Qt.darker(accentColor, 1.14) : accentColor
                    scale: hovered ? 1.015 : 1.0
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

                    HoverHandler { id: dayHover }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.round((parent.width - width) / 2)
                        width: Math.min(Math.ceil(implicitWidth), Math.ceil(parent.width) + 2)
                        text: dayNum
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Bold
                        font.pixelSize: bodyRoot.dayFontSize
                        color: dayCell.displayTextColor
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                    }
                }
            }

            Component {
                id: calDayGlassDelegate
                Rectangle {
                    id: dayCell
                    readonly property bool todayCell: isToday
                    readonly property bool hovered: dayHover.hovered
                    readonly property color accentColor: isToday ? (Festive.decorations ? Festive.red : window.textAccent) : (!isCurrentMonth ? ThemeBackend.surface0 : "transparent")
                    readonly property bool needsGlass: isToday || !isCurrentMonth
                    readonly property bool glassActive: dayGlassLoader.item !== null && dayGlassLoader.item.active
                    readonly property color rawTextColor: isCurrentMonth ? ThemeBackend.text : ThemeBackend.subtext0
                    readonly property color displayTextColor: (glassActive && (0.2126 * rawTextColor.r + 0.7152 * rawTextColor.g + 0.0722 * rawTextColor.b) < 0.5) ? ThemeBackend.text : rawTextColor
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 1
                    z: todayCell && Festive.decorations ? 2 : 0
                    radius: window.s(5)
                    clip: !glassActive
                    color: glassActive ? "transparent" : (hovered ? Qt.darker(accentColor, 1.14) : accentColor)
                    scale: hovered ? 1.015 : 1.0
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

                    HoverHandler { id: dayHover }

                    Loader {
                        id: dayGlassLoader
                        anchors.fill: parent
                        active: dayCell.needsGlass
                        sourceComponent: dayCellGlassComp
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.round((parent.width - width) / 2)
                        width: Math.min(Math.ceil(implicitWidth), Math.ceil(parent.width) + 2)
                        text: dayNum
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Bold
                        font.pixelSize: bodyRoot.dayFontSize
                        color: dayCell.displayTextColor
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                    }
                }
            }

            Component {
                id: dayCellGlassComp
                GlassFill {
                    readonly property Item cell: parent ? parent.parent : null
                    anchors.fill: parent
                    shadow: 1
                    radius: window.s(5)
                    press: cell && cell.hovered ? 0.25 : 0
                    Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                    tintColor: cell ? cell.accentColor : "transparent"
                    tintAmount: (cell && cell.hovered ? 0.42 : 0.3) * (cell && cell.todayCell ? 2.6 : 1.0)
                    Behavior on tintAmount { NumberAnimation { duration: 150 } }
                }
            }

            Flickable {
                id: bodyScroll
                anchors.fill: parent
                contentWidth: width
                contentHeight: window.vertical ? window.verticalContentHeight : height
                interactive: window.vertical && contentHeight > height + 0.5
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick
                clip: true

                Item {
                    id: bodyContent
                    width: bodyScroll.width
                    height: bodyScroll.contentHeight

            GridLayout {
                id: mainGrid
                anchors.fill: parent
                anchors.margins: window.vertical ? window.bodyMargin : window.s(28)
                columns: window.vertical ? 1 : 3
                rowSpacing: window.vertical ? window.bodyRowSpacing : window.s(16)
                columnSpacing: window.s(24)

                Rectangle {
                    id: calendarRect
                    Layout.row: window.vertical ? 2 : 0
                    Layout.column: 0
                    Layout.fillWidth: window.vertical
                    Layout.preferredWidth: window.s(270)
                    Layout.preferredHeight: window.vertical ? window.calendarRowHeight : window.s(330)
                    Layout.alignment: Qt.AlignVCenter
                    color: calendarGlass.active ? "transparent" : (Festive.decorations ? Qt.alpha(Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.16)), 0.28) : Qt.alpha(ThemeBackend.surface0, 0.2))
                    radius: window.calendarCardRadius

                    opacity: window.introCalendar
                    transform: Translate { x: -window.s(40) * (1.0 - window.introCalendar) }

                    GlassFill {
                        id: calendarGlass
                        anchors.fill: parent
                        radius: parent.radius
                        tintColor: Festive.decorations ? Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.16)) : ThemeBackend.surface0
                        tintAmount: 0.25
                    }

                    HoverHandler { id: calHover }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.topMargin: window.s(12)
                        anchors.bottomMargin: window.s(12)
                        anchors.leftMargin: window.s(14)
                        anchors.rightMargin: window.s(14)
                        spacing: 0

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.bottomMargin: window.s(12)
                            layoutDirection: I18n.layoutDirection

                            Item {
                                id: todayJumpSlot
                                Layout.preferredWidth: window.s(28)
                                Layout.preferredHeight: window.s(28)
                                opacity: window.targetMonthOffset !== 0 ? 1.0 : 0.0
                                visible: opacity > 0
                                Behavior on opacity { NumberAnimation { duration: 250 } }

                                Loader {
                                    anchors.fill: parent
                                    active: Festive.decorations && todayJumpSlot.visible
                                    sourceComponent: Component {
                                        CalendarControlChristmasGlow {
                                            glowColor: todayJumpBtn.isHoveredOrHighlighted ? Festive.gold : Festive.red
                                            activeGlow: true
                                            running: window.visible
                                        }
                                    }
                                }

                                IconButton {
                                    id: todayJumpBtn
                                    anchors.fill: parent
                                    size: window.s(28)
                                    cornerRadius: window.calendarNavRadius
                                    buttonIcon: "󰃭"
                                    iconFontSize: window.s(14)
                                    accentColor: Festive.decorations ? Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.28)) : ThemeBackend.surface0
                                    textColor: Festive.decorations && isHoveredOrHighlighted ? Festive.gold : ThemeBackend.text
                                    onClicked: { if (window.targetMonthOffset !== 0) window.setMonthOffset(0) }
                                }

                                Loader {
                                    anchors.fill: parent
                                    active: Festive.decorations && todayJumpSlot.visible
                                    sourceComponent: Component {
                                        CalendarControlChristmasOver {
                                            detailKind: "bow"
                                            accentColor: Festive.red
                                            seed: 67
                                            running: window.visible
                                        }
                                    }
                                }
                            }

                            Item {
                                Layout.preferredWidth: window.s(28)
                                Layout.preferredHeight: window.s(28)

                                Loader {
                                    anchors.fill: parent
                                    active: Festive.decorations
                                    sourceComponent: Component {
                                        CalendarControlChristmasGlow {
                                            glowColor: prevMonthBtn.isHoveredOrHighlighted ? Qt.tint(Festive.green, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.45)) : Festive.green
                                            activeGlow: prevMonthBtn.isHoveredOrHighlighted
                                            running: window.visible
                                        }
                                    }
                                }

                                IconButton {
                                    id: prevMonthBtn
                                    anchors.fill: parent
                                    size: window.s(28)
                                    cornerRadius: window.calendarNavRadius
                                    buttonIcon: I18n.rtl ? "" : ""
                                    iconFontSize: window.s(14)
                                    accentColor: Festive.decorations ? Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.24)) : ThemeBackend.surface0
                                    textColor: Festive.decorations && isHoveredOrHighlighted ? Festive.gold : ThemeBackend.text
                                    onClicked: window.setMonthOffset(window.targetMonthOffset - 1)
                                }

                                Loader {
                                    anchors.fill: parent
                                    active: Festive.decorations
                                    sourceComponent: Component {
                                        CalendarControlChristmasOver {
                                            detailKind: "holly"
                                            mirrored: I18n.rtl
                                            accentColor: Festive.red
                                            seed: 71
                                            running: window.visible
                                        }
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: window.targetMonthName.toUpperCase()
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.Black
                                font.pixelSize: window.s(14)
                                fontSizeMode: Text.Fit
                                minimumPixelSize: window.s(8)
                                color: ThemeBackend.text
                                horizontalAlignment: Text.AlignHCenter

                                opacity: window.calendarContentOpacity
                                transform: Translate { x: window.calendarContentOffset }
                            }

                            Item {
                                Layout.preferredWidth: window.s(28)
                                Layout.preferredHeight: window.s(28)

                                Loader {
                                    anchors.fill: parent
                                    active: Festive.decorations
                                    sourceComponent: Component {
                                        CalendarControlChristmasGlow {
                                            glowColor: nextMonthBtn.isHoveredOrHighlighted ? Qt.tint(Festive.green, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.45)) : Festive.green
                                            activeGlow: nextMonthBtn.isHoveredOrHighlighted
                                            running: window.visible
                                        }
                                    }
                                }

                                IconButton {
                                    id: nextMonthBtn
                                    anchors.fill: parent
                                    size: window.s(28)
                                    cornerRadius: window.calendarNavRadius
                                    buttonIcon: I18n.rtl ? "" : ""
                                    iconFontSize: window.s(14)
                                    accentColor: Festive.decorations ? Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.24)) : ThemeBackend.surface0
                                    textColor: Festive.decorations && isHoveredOrHighlighted ? Festive.gold : ThemeBackend.text
                                    onClicked: window.setMonthOffset(window.targetMonthOffset + 1)
                                }

                                Loader {
                                    anchors.fill: parent
                                    active: Festive.decorations
                                    sourceComponent: Component {
                                        CalendarControlChristmasOver {
                                            detailKind: "holly"
                                            mirrored: !I18n.rtl
                                            accentColor: Festive.red
                                            seed: 73
                                            running: window.visible
                                        }
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.bottomMargin: window.s(4)
                            spacing: 0
                            layoutDirection: I18n.layoutDirection

                            Repeater {
                                model: [I18n.t("calendar.days.mo"), I18n.t("calendar.days.tu"), I18n.t("calendar.days.we"), I18n.t("calendar.days.th"), I18n.t("calendar.days.fr"), I18n.t("calendar.days.sa"), I18n.t("calendar.days.su")]
                                Text {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    text: modelData
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: Font.Black
                                    font.pixelSize: window.s(11.5)
                                    color: ThemeBackend.overlay0
                                    horizontalAlignment: Text.AlignHCenter
                                }
                            }
                        }

                        Item {
                            id: calGridHost
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            opacity: window.calendarContentOpacity
                            transform: Translate { x: window.calendarContentOffset }

                            readonly property Item todayItem: (window.todayCellIndex >= 0 && window.todayCellIndex < calDayRepeater.count) ? calDayRepeater.itemAt(window.todayCellIndex) : null

                            Loader {
                                z: 0
                                x: calGridHost.todayItem ? calGridHost.todayItem.x : 0
                                y: calGridHost.todayItem ? calGridHost.todayItem.y : 0
                                width: calGridHost.todayItem ? calGridHost.todayItem.width : 0
                                height: calGridHost.todayItem ? calGridHost.todayItem.height : 0
                                active: Festive.decorations && calGridHost.todayItem !== null
                                sourceComponent: Component {
                                    CalendarControlChristmasGlow {
                                        glowColor: Qt.tint(Festive.red, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.28))
                                        activeGlow: true
                                        running: window.visible
                                        spreadX: 20
                                        spreadY: 16
                                    }
                                }
                            }

                            GridLayout {
                                z: 1
                                anchors.fill: parent
                                columns: 7
                                rowSpacing: window.s(2)
                                columnSpacing: window.s(3)
                                layoutDirection: I18n.layoutDirection

                                Repeater {
                                    id: calDayRepeater
                                    model: calendarModel
                                    delegate: ThemeBackend.liquidGlass ? calDayGlassDelegate : calDayPlainDelegate
                                }
                            }

                            Loader {
                                z: 2
                                x: calGridHost.todayItem ? calGridHost.todayItem.x : 0
                                y: calGridHost.todayItem ? calGridHost.todayItem.y : 0
                                width: calGridHost.todayItem ? calGridHost.todayItem.width : 0
                                height: calGridHost.todayItem ? calGridHost.todayItem.height : 0
                                active: Festive.decorations && calGridHost.todayItem !== null
                                sourceComponent: Component {
                                    CalendarControlChristmasOver {
                                        detailKind: "star"
                                        mirrored: I18n.rtl
                                        seed: 79
                                        running: window.visible
                                    }
                                }
                            }
                        }
                    }
                }

                Item {
                    id: centralHub
                    Layout.row: 0
                    Layout.column: window.vertical ? 0 : 1
                    Layout.fillWidth: true
                    Layout.fillHeight: !window.vertical
                    Layout.preferredHeight: window.vertical ? window.hubHeight : -1

                    OrbitCenter {
                        id: orbitCenter
                        anchors.fill: parent
                        currentHour: window.currentHour
                        weatherData: window.weatherData
                        weatherView: window.weatherView
                        textAccent: window.textAccent
                        secondPulse: window.secondPulse
                        active: window.visible
                        intro: window.introClock
                        plugin: window.plugin
                        transitionSpin: window.orbitSpin
                        transitionScale: window.orbitTransitionScale
                        transitionOpacity: window.orbitTransitionOpacity
                        transitionOffset: window.orbitTransitionOffset
                        wheelSpin: window.wheelSpin
                    }
                }

                Item {
                    id: weatherContainer
                    Layout.row: window.vertical ? 1 : 0
                    Layout.column: window.vertical ? 0 : 2
                    Layout.fillWidth: window.vertical
                    Layout.fillHeight: true
                    Layout.preferredWidth: window.s(260)
                    Layout.preferredHeight: window.vertical ? window.weatherRowHeight : -1

                    opacity: window.introWeather
                    transform: Translate { x: window.s(40) * (1.0 - window.introWeather) }

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: window.s(10)

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: window.s(10)
                            layoutDirection: I18n.layoutDirection

                            IconButton {
                                Layout.preferredWidth: window.s(28)
                                Layout.preferredHeight: window.s(28)
                                size: window.s(28)
                                cornerRadius: window.s(8)
                                buttonIcon: I18n.rtl ? "" : ""
                                iconFontSize: window.s(12)
                                accentColor: ThemeBackend.surface0
                                textColor: isHoveredOrHighlighted ? window.textAccent : ThemeBackend.overlay1
                                onClicked: window.setWeatherView(window.targetWeatherView - 1)
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: window.wx === null ? "--" : (window.dayData && window.dayData.day_full ? window.dayData.day_full.toUpperCase() : I18n.t("calendar.loading"))
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.Black
                                font.pixelSize: window.s(14)
                                fontSizeMode: Text.Fit
                                minimumPixelSize: window.s(8)
                                color: ThemeBackend.text
                            }

                            IconButton {
                                Layout.preferredWidth: window.s(28)
                                Layout.preferredHeight: window.s(28)
                                size: window.s(28)
                                cornerRadius: window.s(8)
                                buttonIcon: I18n.rtl ? "" : ""
                                iconFontSize: window.s(12)
                                accentColor: ThemeBackend.surface0
                                textColor: isHoveredOrHighlighted ? window.textAccent : ThemeBackend.overlay1
                                onClicked: window.setWeatherView(window.targetWeatherView + 1)
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            Text {
                                Layout.alignment: window.vertical ? Qt.AlignHCenter : Qt.AlignRight
                                text: (window.offline ? "--" : window.displayedTemp.toFixed(1)) + window.weatherUnitSym
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.Black
                                font.pixelSize: window.s(58)
                                color: window.tempGlowColor
                                style: Text.Outline
                                styleColor: window.isTempAnimating ? Qt.alpha(window.tempGlowColor, 0.5) : Qt.alpha(ThemeBackend.crust, 0.4)

                                Behavior on color { ColorAnimation { duration: 250 } }
                                Behavior on styleColor { ColorAnimation { duration: 250 } }
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: window.vertical ? Text.AlignHCenter : Text.AlignRight
                                text: window.cityName
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.Bold
                                font.pixelSize: window.s(14)
                                color: ThemeBackend.text
                                elide: Text.ElideRight
                                visible: text !== ""
                            }

                            Text {
                                Layout.fillWidth: true
                                Layout.topMargin: window.s(2)
                                horizontalAlignment: window.vertical ? Text.AlignHCenter : Text.AlignRight
                                text: window.dayData ? window.dayData.desc : ""
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.Medium
                                font.pixelSize: window.s(13)
                                elide: Text.ElideRight
                                color: window.textAccent
                                Behavior on color { ColorAnimation { duration: 1000 } }
                                opacity: window.dayOpacity
                            }
                        }

                        Item { Layout.fillHeight: true }

                        Item {
                            id: dayStrip
                            Layout.fillWidth: true
                            Layout.preferredHeight: window.s(70)

                            Rectangle {
                                id: dayHighlight
                                readonly property Item currentItem: dayRepeater.count > 0 ? dayRepeater.itemAt(Math.min(window.targetWeatherView, dayRepeater.count - 1)) : null
                                property real targetLeft: currentItem ? currentItem.x : 0
                                property real targetRight: currentItem ? currentItem.x + currentItem.width : 0
                                property real actualLeft: targetLeft
                                property real actualRight: targetRight
                                property int prevIdx: window.targetWeatherView
                                property int curIdx: window.targetWeatherView

                                onCurIdxChanged: {
                                    if (curIdx > prevIdx) { dayRightAnim.duration = 200; dayLeftAnim.duration = 350; }
                                    else if (curIdx < prevIdx) { dayLeftAnim.duration = 200; dayRightAnim.duration = 350; }
                                    prevIdx = curIdx;
                                }

                                Behavior on actualLeft { NumberAnimation { id: dayLeftAnim; duration: 250; easing.type: Easing.OutExpo } }
                                Behavior on actualRight { NumberAnimation { id: dayRightAnim; duration: 250; easing.type: Easing.OutExpo } }

                                readonly property bool isMoving: Math.abs(actualLeft - targetLeft) > 0.5 || Math.abs(actualRight - targetRight) > 0.5
                                property real lift: (dayHighlightGlass.active && isMoving) ? 1.0 : 0.0
                                Behavior on lift { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                                x: actualLeft
                                width: Math.max(0, actualRight - actualLeft)
                                height: parent.height
                                radius: window.s(9)
                                scale: 1.0 + 0.1 * lift
                                transformOrigin: Item.Center
                                visible: dayRepeater.count > 0
                                color: dayHighlightGlass.active ? "transparent" : Qt.alpha(Festive.decorations ? Festive.red : window.textAccent, 0.2)
                                Behavior on color { ColorAnimation { duration: 150 } }

                                GlassFill {
                                    id: dayHighlightGlass
                                    anchors.fill: parent
                                    radius: parent.radius
                                    tintColor: Festive.decorations ? Festive.red : window.textAccent
                                    tintAmount: 0.4
                                    shadow: 1
                                    press: 0.35 + 0.65 * dayHighlight.lift
                                }

                                Loader {
                                    z: 5
                                    anchors.fill: parent
                                    active: Festive.decorations
                                    sourceComponent: Component {
                                        FestivePillDecor {
                                            radius: window.s(9)
                                            u: window.s(0.8)
                                            compact: true
                                            active: true
                                            running: window.visible
                                            mirrored: I18n.rtl
                                            seed: 43
                                            bulbColor: Festive.gold
                                            bulbPeriod: 1350
                                            idleRing: 0.55
                                            activeRing: 0.78
                                            showHolly: false
                                            showGarland: false
                                            showHat: false
                                            showSparkle: false
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                spacing: window.s(4)
                                layoutDirection: I18n.layoutDirection

                                Repeater {
                                    id: dayRepeater
                                    model: window.stripDays

                                    Rectangle {
                                        id: dayCell
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        Layout.preferredWidth: 1

                                        readonly property bool selected: index === window.targetWeatherView
                                        readonly property bool glassActive: dayCellGlassLoader.item !== null && dayCellGlassLoader.item.active
                                        readonly property real dMin: Number(modelData.min)
                                        readonly property real dMax: Number(modelData.max)
                                        readonly property bool hasRange: !window.offline && !isNaN(dMin) && !isNaN(dMax) && isFinite(window.rangeMin) && isFinite(window.rangeMax)
                                        readonly property real span: Math.max(0.0001, window.rangeMax - window.rangeMin)

                                        radius: window.s(9)
                                        color: (selected || glassActive) ? "transparent" : (dayMa.containsMouse ? Qt.alpha(ThemeBackend.surface0, 0.6) : "transparent")
                                        Behavior on color { ColorAnimation { duration: 150 } }

                                        Loader {
                                            id: dayCellGlassLoader
                                            anchors.fill: parent
                                            active: ThemeBackend.liquidGlass && dayMa.containsMouse && !dayCell.selected
                                            sourceComponent: Component {
                                                GlassFill {
                                                    anchors.fill: parent
                                                    radius: dayCell.radius
                                                    forceClear: true
                                                    tintColor: ThemeBackend.surface0
                                                    tintAmount: 0.2
                                                    tintStrength: 1.0
                                                    press: dayMa.pressed ? 0.8 : 0.25
                                                }
                                            }
                                        }

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: window.s(4)
                                            spacing: window.s(2)

                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.day || ""
                                                font.family: ThemeBackend.fontFamily
                                                font.weight: Font.Black
                                                font.pixelSize: window.s(10.5)
                                                color: dayCell.selected ? ThemeBackend.text : ThemeBackend.overlay1
                                                horizontalAlignment: Text.AlignHCenter
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.icon || ""
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: window.s(15)
                                                color: modelData.hex || ThemeBackend.text
                                                horizontalAlignment: Text.AlignHCenter
                                            }

                                            Item {
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: window.s(4)
                                                Layout.leftMargin: window.s(4)
                                                Layout.rightMargin: window.s(4)

                                                Rectangle {
                                                    anchors.fill: parent
                                                    radius: height / 2
                                                    color: Qt.alpha(ThemeBackend.overlay0, 0.3)
                                                }

                                                Rectangle {
                                                    visible: dayCell.hasRange
                                                    height: parent.height
                                                    radius: height / 2
                                                    x: (dayCell.dMin - window.rangeMin) / dayCell.span * (parent.width - width)
                                                    width: Math.max(parent.height, (dayCell.dMax - dayCell.dMin) / dayCell.span * parent.width)
                                                    color: modelData.hex || window.textAccent
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: dayCell.hasRange ? Math.round(dayCell.dMax) + "°" : "--"
                                                font.family: ThemeBackend.fontFamily
                                                font.weight: Font.Bold
                                                font.pixelSize: window.s(10.5)
                                                color: ThemeBackend.text
                                                horizontalAlignment: Text.AlignHCenter
                                            }
                                        }

                                        MouseArea {
                                            id: dayMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: window.setWeatherView(index)
                                        }
                                    }
                                }
                            }
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            rowSpacing: window.s(8)
                            columnSpacing: window.s(8)
                            layoutDirection: I18n.layoutDirection

                            Repeater {
                                model: 4

                                ClickButton {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    Layout.preferredHeight: window.s(40)
                                    cornerRadius: window.s(9)
                                    horizontalPadding: window.s(8)

                                    buttonIcon: index === 0 ? "" : index === 1 ? "" : index === 2 ? "" : ""
                                    buttonText: window.offline ? "--" : window.targetDayData ? (
                                        index === 0 ? window.targetDayData.wind + " " + (window.weatherUnit === "imperial" ? I18n.t("widgets.weather.mph", "mph") : I18n.t("widgets.weather.kmh", "km/h")) :
                                        index === 1 ? window.targetDayData.humidity + "%" :
                                        index === 2 ? window.targetDayData.pop + "%" :
                                        window.targetDayData.feels_like + "°"
                                    ) : "--"
                                    subText: index === 0 ? I18n.t("calendar.weather.wind") : index === 1 ? I18n.t("calendar.weather.humid") : index === 2 ? I18n.t("calendar.weather.rain") : I18n.t("calendar.weather.feels")

                                    iconFontSize: window.s(14)
                                    textFontSize: window.s(11.5)

                                    accentColor: ThemeBackend.surface0
                                    textColor: isHoveredOrHighlighted ? window.textAccent : ThemeBackend.overlay0
                                }
                            }
                        }
                    }
                }
            }
                }
            }

            Loader {
                z: 200
                anchors.fill: parent
                active: Festive.decorations
                sourceComponent: Component {
                    CalendarChristmasOver {
                        popup: window
                    }
                }
            }
        }
    }
}
