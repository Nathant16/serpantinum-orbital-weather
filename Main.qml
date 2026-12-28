import QtQuick
import qs.sdk

PluginMain {
    id: root

    property bool panelOpen: false

    signal toggleRequested()
    signal openRequested()
    signal closeRequested()

    Ipc {
        function toggle(): string {
            root.toggleRequested();
            return "ok";
        }

        function open(): string {
            root.openRequested();
            return "ok";
        }

        function close(): string {
            root.closeRequested();
            return "ok";
        }

        function status(): string {
            return root.panelOpen ? "open" : "closed";
        }
    }
}
