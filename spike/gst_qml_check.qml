import QtQuick
import Quickshell
import org.freedesktop.gstreamer.Qt6GLVideoItem
ShellRoot {
    Component { id: c; GstGLQt6VideoItem {} }
    Component.onCompleted: { const o = c.createObject(null); console.warn("GSTQML item", o !== null); }
}
