import QtQuick
import qs.Common
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.Services

// Where picture and sound come from, and how the window behaves.
Column {
    id: root

    readonly property real menuWidth: Math.min(190, width * 0.58)

    spacing: Style.spacingXS

    SectionTitle {
        text: "Source"
    }

    DDropdown {
        width: parent.width
        dropdownWidth: root.menuWidth
        addHorizontalPadding: true
        text: "Camera"
        enabled: Cam.idle && Cam.cameras.length > 0
        options: Cam.cameras.length ? Cam.cameras.map(c => c.description) : ["None"]
        optionValues: Cam.cameras.length ? Cam.cameras.map(c => c.id.toString()) : ["none"]
        currentValue: Cam.cameras.length ? Cam.camera.id.toString() : "none"
        onValueChanged: value => Cam.useCamera(value)
    }

    DDropdown {
        width: parent.width
        dropdownWidth: root.menuWidth
        addHorizontalPadding: true
        text: "Resolution"
        enabled: Cam.idle && Cam.resolutions.length > 0
        options: ["Automatic"].concat(Cam.resolutions.map(r => r.key.replace("x", " × ") + ", " + r.rate + " fps"))
        optionValues: ["auto"].concat(Cam.resolutions.map(r => r.key))
        currentValue: Cam.resolution || "auto"
        onValueChanged: value => Cam.useResolution(value === "auto" ? "" : value)
    }

    DDropdown {
        width: parent.width
        dropdownWidth: root.menuWidth
        addHorizontalPadding: true
        text: "Microphone"
        enabled: Cam.idle
        options: ["Automatic", "No sound"].concat(Cam.mics.map(m => m.description))
        optionValues: ["auto", "none"].concat(Cam.mics.map(m => m.id.toString()))
        currentValue: Cam.wantsSound ? Cam.micId || "auto" : "none"
        onValueChanged: value => Prefs.mic = value === "auto" ? "" : value
    }

    SectionTitle {
        text: "Window"
    }

    DDropdown {
        width: parent.width
        dropdownWidth: root.menuWidth
        addHorizontalPadding: true
        text: "Preview"
        description: "Saved files are never cropped"
        options: ["Automatic", "Whole picture", "Fill window"]
        optionValues: ["auto", "whole", "fill"]
        currentValue: Prefs.fill
        onValueChanged: value => Prefs.fill = value
    }

    DToggle {
        text: "Less movement"
        description: "Turns off most animations"
        checked: Prefs.lessMotion
        onToggled: on => Prefs.lessMotion = on
    }
}
