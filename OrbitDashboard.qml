import QtQuick
import Quickshell
import Quickshell.Wayland
import qs as Shell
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
    readonly property real cornerRadius: Math.min(Shell.ThemeBackend.borderRadius || Shell.Scaler.s(12), Shell.Scaler.s(28))
    readonly property real modularGap: (sr.isSolidBar || sr.isFillBar) ? 0 : Shell.Scaler.s(10)
    readonly property bool barHidden: sr.barAutohide || !sr.isBarEnabledOnScreen(root.screen)
    readonly property real edgeOffset: (barHidden ? 0 : sr.barInset) + modularGap

    readonly property real panelWidth: {
        let w = vertical ? Shell.Scaler.s(380) : Shell.Scaler.s(1280);
        return Math.min(w, Math.max(Shell.Scaler.s(320), root.width - Shell.Scaler.s(16)));
    }
    readonly property real panelHeight: {
        let h = vertical ? Shell.Scaler.s(980) : Shell.Scaler.s(420);
        return Math.min(h, Math.max(Shell.Scaler.s(280), root.height - root.edgeOffset - Shell.Scaler.s(16)));
    }
    readonly property real panelX: {
        if (sr.barPosition === "left") return root.edgeOffset;
        if (sr.barPosition === "right") return root.width - root.edgeOffset - root.panelWidth;
        return Math.round((root.width - root.panelWidth) / 2);
    }
    readonly property real panelY: {
        if (sr.barPosition === "top") return root.edgeOffset;
        if (sr.barPosition === "bottom") return root.height - root.edgeOffset - root.panelHeight;
        return Math.round((root.height - root.panelHeight) / 2);
    }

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

    Component.onCompleted: {
        if (plugin && typeof plugin.log === "object") plugin.log.info("orbital calendar ready");
        if (Shell.DashboardController.isVisible) {
            let scr = Shell.DashboardController.screen;
            let scrName = scr && scr.name ? scr.name : "";
            let match = root.myScreen === "" || scrName === "" || scrName === root.myScreen;
            Shell.DashboardController.hide();
            if (match) root.openPanel();
        }
    }

    Connections {
        target: Shell.ShellRouter
        function onSessionLockedChanged() {
            if (Shell.ShellRouter.sessionLocked) root.closePanel();
        }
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
            let scr = Shell.DashboardController.screen;
            let scrName = scr && scr.name ? scr.name : "";
            let match = root.myScreen === "" || scrName === "" || scrName === root.myScreen;
            // Hide the built-in dashboard before it paints its solar arc.
            Shell.DashboardController.hide();
            if (!match) return;
            root.togglePanel();
        }
    }

    Connections {
        target: root.plugin && root.plugin.main ? root.plugin.main : null
        ignoreUnknownSignals: true
        function onToggleRequested() {
            if (root.isFocusedScreen) root.togglePanel();
        }
        function onOpenRequested() {
            if (root.isFocusedScreen) root.openPanel();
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

    Item {
        id: panelHost
        visible: root.panelVisible
        x: root.panelX
        y: root.panelY
        width: root.panelWidth
        height: root.panelHeight
        opacity: root.reveal
        scale: 0.97 + 0.03 * root.reveal
        transformOrigin: root.sr.barPosition === "bottom" ? Item.Bottom : (root.vertical && root.sr.barPosition === "right" ? Item.Right : Item.Top)
        transform: Translate {
            readonly property real away: (1.0 - root.reveal) * Shell.Scaler.s(10)
            x: {
                if (root.vertical && root.sr.barPosition === "left") return -away;
                if (root.vertical && root.sr.barPosition === "right") return away;
                return 0;
            }
            y: {
                if (root.sr.barPosition === "top") return -away;
                if (root.sr.barPosition === "bottom") return away;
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
            cornerTopLeft: root.cornerRadius
            cornerTopRight: root.cornerRadius
            cornerBottomLeft: root.cornerRadius
            cornerBottomRight: root.cornerRadius
        }
    }
}
