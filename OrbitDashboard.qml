import QtQuick
import Quickshell
import Quickshell.Wayland
import qs as Shell
import qs.reusables
import qs.sdk

// Replacement calendar dashboard: watches the built-in calendar surface,
// puts it away before it paints and shows the same dashboard with the old
// orbital weather ring in the centre. The current weather panel on the right
// is kept as it is.
PluginWindow {
    id: root
    layer: "overlay"
    exclusiveZone: -1
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    property bool panelOpen: false
    property bool panelVisible: false
    property real reveal: 0
    property int focusAttempts: 0

    readonly property var sr: Shell.SurfaceRegistry
    readonly property string myScreen: root.screen && root.screen.name ? root.screen.name : ""
    readonly property bool vertical: sr.isSideBar
    readonly property string barStyle: sr.barStyle
    readonly property string barPosition: sr.barPosition
    readonly property real barHeight: Math.round(Shell.Scaler.s(sr.barRawHeight))
    readonly property real barInset: sr.barInset
    readonly property bool isSolid: sr.isSolidBar || sr.isFillBar
    readonly property real cornerRadius: Math.min(Shell.ThemeBackend.borderRadius || Shell.Scaler.s(12), Shell.Scaler.s(28))
    readonly property bool barHidden: sr.barAutohide || !sr.isBarEnabledOnScreen(root.screen)
    // Use the same attachment rules as Serpantinum's built-in dashboard: solid
    // and fill bars join with no gap and flat touching corners, modular bars
    // keep the standard gap and rounded corners, and the panel follows the bar
    // span when the bar is shorter than the panel.
    readonly property real modularGap: isSolid ? 0 : Math.round(Shell.Scaler.s(10))
    readonly property real edgeOffset: (barHidden ? 0 : barInset) + modularGap
    readonly property real horizontalInset: !barHidden && vertical ? edgeOffset : 0
    readonly property real verticalInset: !barHidden && !vertical ? edgeOffset : 0
    readonly property var masterWindow: Shell.ShellRouter.masterWindow

    readonly property var barSpan: {
        let _rev = sr.windowsRevision;
        return typeof sr.barSpanOn === "function" ? sr.barSpanOn(root.myScreen) : ({ "valid": false });
    }
    readonly property bool hasBarSpan: !!(barSpan && barSpan.valid)
    readonly property real spanStart: hasBarSpan ? (vertical ? barSpan.minY : barSpan.minX) : 0
    readonly property real spanEnd: hasBarSpan ? (vertical ? barSpan.maxY : barSpan.maxX) : (vertical ? root.height : root.width)
    readonly property real barEndRadius: Math.min(barStyle === "fill" ? Shell.Scaler.s(12) : (Shell.ThemeBackend.borderRadius || Shell.Scaler.s(12)), barHeight / 2)

    readonly property real panelWidth: {
        let w = vertical ? Shell.Scaler.s(380) : Shell.Scaler.s(1280);
        return Math.min(w, Math.max(Shell.Scaler.s(320), root.width - root.horizontalInset - Shell.Scaler.s(16)));
    }
    readonly property real panelHeight: {
        let h = vertical ? Shell.Scaler.s(980) : Shell.Scaler.s(420);
        return Math.min(h, Math.max(Shell.Scaler.s(280), root.height - root.verticalInset - Shell.Scaler.s(16)));
    }

    function fitToBar(pos, len, lo, hi) {
        let extent = hi + len + lo;
        if (typeof sr.fitToBar === "function") {
            return sr.fitToBar(pos, len, hasBarSpan ? spanStart : 0, hasBarSpan ? spanEnd : 0, extent, lo, barEndRadius, cornerRadius, isSolid);
        }
        return Math.max(lo, Math.min(hi, pos));
    }

    readonly property real alongStart: {
        let extent = vertical ? root.height : root.width;
        let length = vertical ? root.panelHeight : root.panelWidth;
        return Math.round(root.fitToBar(Math.floor((extent - length) / 2), length, 0, extent - length));
    }

    readonly property real panelX: {
        if (barPosition === "left") return root.edgeOffset;
        if (barPosition === "right") return root.width - root.edgeOffset - root.panelWidth;
        return root.alongStart;
    }
    readonly property real panelY: {
        if (barPosition === "top") return root.edgeOffset;
        if (barPosition === "bottom") return root.height - root.edgeOffset - root.panelHeight;
        return root.alongStart;
    }

    readonly property bool startOnBar: (vertical ? root.panelY : root.panelX) >= root.spanStart + root.barEndRadius - 1
    readonly property bool endOnBar: (vertical ? root.panelY + root.panelHeight : root.panelX + root.panelWidth) <= root.spanEnd - root.barEndRadius + 1
    readonly property bool flatStart: root.isSolid && root.startOnBar
    readonly property bool flatEnd: root.isSolid && root.endOnBar
    readonly property real panelTopLeftRadius: (barPosition === "top" || barPosition === "left") && root.flatStart ? 0 : root.cornerRadius
    readonly property real panelTopRightRadius: ((barPosition === "top" && root.flatEnd) || (barPosition === "right" && root.flatStart)) ? 0 : root.cornerRadius
    readonly property real panelBottomLeftRadius: ((barPosition === "bottom" && root.flatStart) || (barPosition === "left" && root.flatEnd)) ? 0 : root.cornerRadius
    readonly property real panelBottomRightRadius: (barPosition === "bottom" || barPosition === "right") && root.flatEnd ? 0 : root.cornerRadius

    // Closed or fading out: click-through. Open: full-screen input so outside clicks close it.
    mask: root.panelOpen ? null : emptyMask
    keyboardFocus: root.panelOpen
    // Take keyboard while open so Escape and the arrow keys work right away.
    WlrLayershell.keyboardFocus: root.panelOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Region { id: emptyMask }

    function openPanel() {
        if (root.panelOpen) return;
        root.panelOpen = true;
        root.panelVisible = true;
        closeAnim.stop();
        openAnim.restart();
        root.focusAttempts = 0;
        root.tryFocus();
        focusTimer.restart();
    }

    function closePanel() {
        if (!root.panelOpen) return;
        focusTimer.stop();
        root.panelOpen = false;
        openAnim.stop();
        if (root.panelVisible) {
            closeAnim.restart();
        } else {
            root.reveal = 0;
        }
    }

    function togglePanel() {
        if (root.panelOpen) root.closePanel();
        else root.openPanel();
    }

    function tryFocus() {
        if (!root.panelOpen) return;
        if (typeof root.requestActivate === "function") root.requestActivate();
        if (orbitPanel) orbitPanel.forceActiveFocus();
    }

    onPanelOpenChanged: {
        if (plugin && plugin.main) plugin.main.panelOpen = root.panelOpen;
    }

    function matchesDashboardScreen(scr) {
        if (root.screen && scr && root.screen === scr) return true;
        let scrName = scr && scr.name ? scr.name : "";
        return root.myScreen === "" || scrName === "" || scrName === root.myScreen;
    }

    Component.onCompleted: {
        if (plugin && typeof plugin.log === "object") plugin.log.info("orbital calendar ready");
        if (Shell.DashboardController.isVisible) {
            if (!root.matchesDashboardScreen(Shell.DashboardController.screen)) return;
            Shell.DashboardController.hide();
            root.openPanel();
        }
    }

    Component.onDestruction: {
        if (root.panelOpen && plugin && plugin.main) plugin.main.panelOpen = false;
    }

    Connections {
        target: Shell.ShellRouter
        function onSessionLockedChanged() {
            if (Shell.ShellRouter.sessionLocked) root.closePanel();
        }
    }

    // The shell closes its calendar when another popup opens (music, launcher,
    // clipboard, tray menus, ...). Our replacement panel is not in the shell's
    // surface registry, so follow the same popups and close with them.
    Connections {
        target: root.masterWindow
        ignoreUnknownSignals: true
        function onTargetActiveChanged() {
            if (root.masterWindow && root.masterWindow.targetActive !== "hidden") root.closePanel();
        }
        function onCurrentActiveChanged() {
            if (root.masterWindow && root.masterWindow.currentActive !== "hidden") root.closePanel();
        }
    }

    Connections {
        target: Shell.LauncherController
        ignoreUnknownSignals: true
        function onIsVisibleChanged() { if (Shell.LauncherController.isVisible) root.closePanel(); }
    }

    Connections {
        target: Shell.ClipboardController
        ignoreUnknownSignals: true
        function onIsVisibleChanged() { if (Shell.ClipboardController.isVisible) root.closePanel(); }
    }

    Connections {
        target: Shell.SideMusicController
        ignoreUnknownSignals: true
        function onIsVisibleChanged() { if (Shell.SideMusicController.isVisible) root.closePanel(); }
    }

    Connections {
        target: Shell.DesktopMenuController
        ignoreUnknownSignals: true
        function onIsVisibleChanged() { if (Shell.DesktopMenuController.isVisible) root.closePanel(); }
    }

    Connections {
        target: Shell.DockAppMenuController
        ignoreUnknownSignals: true
        function onIsVisibleChanged() { if (Shell.DockAppMenuController.isVisible) root.closePanel(); }
    }

    Connections {
        target: Shell.TrayMenuController
        ignoreUnknownSignals: true
        function onIsVisibleChanged() { if (Shell.TrayMenuController.isVisible) root.closePanel(); }
    }

    Connections {
        target: Shell.PrivacyMenuController
        ignoreUnknownSignals: true
        function onIsVisibleChanged() { if (Shell.PrivacyMenuController.isVisible) root.closePanel(); }
    }

    readonly property bool isFocusedScreen: {
        let focused = Shell.Compositor.focusedScreen();
        let name = focused && focused.name ? focused.name : "";
        return name === "" || name === root.myScreen;
    }

    Connections {
        target: Shell.DashboardController
        function onIsVisibleChanged() {
            if (!Shell.DashboardController.isVisible) return;
            if (!root.matchesDashboardScreen(Shell.DashboardController.screen)) return;
            // Hide the built-in dashboard before it paints its solar arc.
            Shell.DashboardController.hide();
            let main = root.plugin && root.plugin.main ? root.plugin.main : null;
            if (main && main.panelOpen && !root.panelOpen) {
                // A panel is already open on another screen: close it instead of
                // opening a second one here.
                main.closeRequested();
            } else {
                root.togglePanel();
            }
        }
    }

    Connections {
        target: root.plugin && root.plugin.main ? root.plugin.main : null
        ignoreUnknownSignals: true
        function onToggleRequested() {
            if (!root.isFocusedScreen) return;
            let main = root.plugin && root.plugin.main ? root.plugin.main : null;
            if (root.panelOpen) {
                root.closePanel();
            } else if (!main || !main.panelOpen) {
                root.openPanel();
            } else {
                main.closeRequested();
            }
        }
        function onOpenRequested() {
            if (!root.isFocusedScreen) return;
            let main = root.plugin && root.plugin.main ? root.plugin.main : null;
            if (root.panelOpen) return;
            if (main && main.panelOpen) return;
            root.openPanel();
        }
        function onCloseRequested() { root.closePanel(); }
    }

    NumberAnimation {
        id: openAnim
        target: root
        property: "reveal"
        to: 1
        duration: 280
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: closeAnim
        target: root
        property: "reveal"
        to: 0
        duration: 240
        easing.type: Easing.InOutCubic
        onFinished: {
            if (!root.panelOpen) {
                root.reveal = 0;
                root.panelVisible = false;
            }
        }
    }

    Timer {
        id: focusTimer
        interval: 60
        repeat: true
        onTriggered: {
            root.focusAttempts++;
            root.tryFocus();
            if (root.focusAttempts >= 4) stop();
        }
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: root.panelOpen
        onActivated: root.closePanel()
    }

    MouseArea {
        id: outsideArea
        anchors.fill: parent
        enabled: root.panelOpen
        acceptedButtons: Qt.AllButtons
        onClicked: root.closePanel()
        onWheel: function(wheel) { wheel.accepted = true; }
    }

    // Same surface-field glass and bar-end fillets as the built-in dashboard:
    // joins the bar for solid/fill styles and sits in the standard gap for
    // modular styles.
    AttachedSurface {
        id: dashboardSurface
        kind: "orbital-weather"
        visible: root.panelVisible && root.panelWidth > 0 && root.panelHeight > 0
        opacity: root.reveal
        rects: [{
            x: root.panelX,
            y: root.panelY,
            w: root.panelWidth,
            h: root.panelHeight,
            r: [root.panelTopLeftRadius, root.panelTopRightRadius, root.panelBottomRightRadius, root.panelBottomLeftRadius]
        }]
        filletRadius: root.isSolid ? root.cornerRadius : 0
        attachTo: root.isSolid && !root.barHidden ? ["bar"] : []
        publishShape: root.isSolid && !root.barHidden
        edges: root.isSolid && root.barHidden ? [root.barPosition] : []
    }

    Item {
        id: panelHost
        visible: root.panelVisible
        x: root.panelX
        y: root.panelY
        width: root.panelWidth
        height: root.panelHeight
        opacity: root.reveal
        scale: 0.97 + 0.03 * root.reveal
        transformOrigin: root.barPosition === "bottom" ? Item.Bottom : (root.vertical && root.barPosition === "right" ? Item.Right : Item.Top)
        transform: Translate {
            readonly property real away: (1.0 - root.reveal) * Shell.Scaler.s(10)
            x: {
                if (root.vertical && root.barPosition === "left") return -away;
                if (root.vertical && root.barPosition === "right") return away;
                return 0;
            }
            y: {
                if (root.barPosition === "top") return -away;
                if (root.barPosition === "bottom") return away;
                return 0;
            }
        }

        // Swallow clicks on empty parts of the panel so they do not close it.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onWheel: function(wheel) { wheel.accepted = true; }
        }

        OrbitPanel {
            id: orbitPanel
            anchors.fill: parent
            visible: root.panelVisible
            interactive: root.panelOpen
            vertical: root.vertical
            plugin: root.plugin
            backgroundColor: "transparent"
            cornerTopLeft: root.panelTopLeftRadius
            cornerTopRight: root.panelTopRightRadius
            cornerBottomLeft: root.panelBottomLeftRadius
            cornerBottomRight: root.panelBottomRightRadius
        }
    }
}
