//@ pragma Env QT_WAYLAND_DISABLE_WINDOWDECORATION=1
//@ pragma Env QSG_RENDER_LOOP=threaded
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Material
//@ pragma UseQApplication
//@ pragma AppId io.github.thedhamibro.dcam
//@ pragma RenderControl
//@ pragma DiskCache

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.DCommon.Common as DC
import qs.Modules
import qs.Services

ShellRoot {
    id: root

    readonly property string appId: "io.github.thedhamibro.dcam"

    // The Flatpak's runtime is built without ToplevelManager.
    readonly property var ownToplevel: typeof ToplevelManager === "undefined" ? null : ToplevelManager.toplevels.values.find(toplevel => toplevel.appId === appId) ?? null

    function showWindow() {
        if (!windowLoader.active) {
            windowLoader.active = true;
            return;
        }
        if (!ownToplevel)
            return;
        if (ownToplevel.minimized)
            ownToplevel.minimized = false;
        ownToplevel.activate();
    }

    Component.onCompleted: {
        DC.Style.theme = Theme;
        DC.Style.settings = Prefs;
        // X11 window managers draw a title bar themselves.
        DC.Host.ownWindowDecorations = Qt.platform.pluginName !== "xcb";
        Quickshell.watchFiles = Quickshell.env("DCAM_DISABLE_HOT_RELOAD") !== "1";
    }

    Connections {
        target: Backend
        function onShowRequested() {
            root.showWindow();
        }
    }

    LazyLoader {
        id: windowLoader
        active: Quickshell.env("DCAM_START_HIDDEN") !== "1"

        MainWindow {}
    }
}
