pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.DCommon.Common

// Colours for Style, in order: DMS, the user's own matugen file, the built-in Material palette.
Singleton {
    id: root

    // Flatpak points XDG_CACHE_HOME at a private folder, and DMS writes to the real one.
    readonly property string cacheDir: Quickshell.env(Quickshell.env("FLATPAK_ID") ? "HOST_XDG_CACHE_HOME" : "XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache"
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config"

    readonly property var published: dms.palettes ?? matugen.palettes
    readonly property string source: dms.palettes ? "dms" : matugen.palettes ? "matugen" : "builtin"
    readonly property bool isLightMode: published?.mode ? published.mode === "light" : Application.styleHints.colorScheme === Qt.Light
    readonly property var roles: Object.assign({}, isLightMode ? builtinLight : builtinDark, (isLightMode ? published?.light : published?.dark) ?? {})

    property color primary: roles.primary
    property color primaryText: roles.on_primary
    property color primaryContainer: roles.primary_container
    property color secondary: roles.secondary
    property color secondaryContainer: roles.secondary_container
    property color tertiary: roles.tertiary
    property color tertiaryContainer: roles.tertiary_container
    property color surface: roles.surface
    property color surfaceText: roles.on_surface
    property color surfaceVariant: roles.surface_variant
    property color surfaceVariantText: roles.on_surface_variant
    property color surfaceTint: roles.primary
    property color background: roles.surface
    property color outline: roles.outline
    property color outlineVariant: roles.outline_variant
    property color surfaceContainerLowest: roles.surface_container_lowest
    property color surfaceContainerLow: roles.surface_container_low
    property color surfaceContainer: roles.surface_container
    property color surfaceContainerHigh: roles.surface_container_high
    property color surfaceContainerHighest: roles.surface_container_highest
    property color inverseSurface: roles.inverse_surface
    property color inverseOnSurface: roles.inverse_on_surface
    property color error: roles.error
    property color errorContainer: roles.error_container

    // on<Role> next to a <role> property parses as a signal handler, so these are set by Binding.
    property color onPrimaryContainer
    property color onSecondaryContainer
    property color onTertiaryContainer
    property color onError
    property color onErrorContainer
    readonly property list<QtObject> roleBindings: [
        Binding { target: root; property: "onPrimaryContainer"; value: root.roles.on_primary_container },
        Binding { target: root; property: "onSecondaryContainer"; value: root.roles.on_secondary_container },
        Binding { target: root; property: "onTertiaryContainer"; value: root.roles.on_tertiary_container },
        Binding { target: root; property: "onError"; value: root.roles.on_error },
        Binding { target: root; property: "onErrorContainer"; value: root.roles.on_error_container }
    ]

    Behavior on primary { DColorAnim {} }
    Behavior on primaryText { DColorAnim {} }
    Behavior on primaryContainer { DColorAnim {} }
    Behavior on secondary { DColorAnim {} }
    Behavior on secondaryContainer { DColorAnim {} }
    Behavior on tertiary { DColorAnim {} }
    Behavior on tertiaryContainer { DColorAnim {} }
    Behavior on surface { DColorAnim {} }
    Behavior on surfaceText { DColorAnim {} }
    Behavior on surfaceVariant { DColorAnim {} }
    Behavior on surfaceVariantText { DColorAnim {} }
    Behavior on outline { DColorAnim {} }
    Behavior on outlineVariant { DColorAnim {} }
    Behavior on surfaceContainer { DColorAnim {} }
    Behavior on surfaceContainerHigh { DColorAnim {} }
    Behavior on surfaceContainerHighest { DColorAnim {} }

    component PaletteFile: FileView {
        id: file

        property var palettes: null

        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: palettes = null
        onLoaded: {
            try {
                const data = JSON.parse(text());
                const colors = data.colors ?? data;
                palettes = colors.dark || colors.light ? {
                    "mode": data.mode ?? "",
                    "dark": colors.dark,
                    "light": colors.light
                } : null;
            } catch (e) {
                // Caught mid-write. Keep the last good colours, the next change reloads.
                console.warn("theme file is not valid JSON:", file.path);
            }
        }
    }

    PaletteFile {
        id: dms
        path: root.cacheDir + "/dms/dms-colors.json"
    }

    PaletteFile {
        id: matugen
        path: root.configDir + "/dcam/matugen-theme.json"
    }

    readonly property var builtinDark: ({
            "primary": "#D0BCFF", "on_primary": "#381E72", "primary_container": "#4F378B", "on_primary_container": "#EADDFF",
            "secondary": "#CCC2DC", "secondary_container": "#4A4458", "on_secondary_container": "#E8DEF8",
            "tertiary": "#EFB8C8", "tertiary_container": "#633B48", "on_tertiary_container": "#FFD8E4",
            "error": "#F2B8B5", "on_error": "#601410", "error_container": "#8C1D18", "on_error_container": "#F9DEDC",
            "surface": "#141218", "on_surface": "#E6E0E9", "surface_variant": "#49454F", "on_surface_variant": "#CAC4D0",
            "surface_container_lowest": "#0F0D13", "surface_container_low": "#1D1B20", "surface_container": "#211F26",
            "surface_container_high": "#2B2930", "surface_container_highest": "#36343B",
            "outline": "#938F99", "outline_variant": "#49454F", "inverse_surface": "#E6E0E9", "inverse_on_surface": "#322F35"
        })
    readonly property var builtinLight: ({
            "primary": "#6750A4", "on_primary": "#FFFFFF", "primary_container": "#EADDFF", "on_primary_container": "#4F378B",
            "secondary": "#625B71", "secondary_container": "#E8DEF8", "on_secondary_container": "#4A4458",
            "tertiary": "#7D5260", "tertiary_container": "#FFD8E4", "on_tertiary_container": "#633B48",
            "error": "#B3261E", "on_error": "#FFFFFF", "error_container": "#F9DEDC", "on_error_container": "#8C1D18",
            "surface": "#FEF7FF", "on_surface": "#1D1B20", "surface_variant": "#E7E0EC", "on_surface_variant": "#49454F",
            "surface_container_lowest": "#FFFFFF", "surface_container_low": "#F7F2FA", "surface_container": "#F3EDF7",
            "surface_container_high": "#ECE6F0", "surface_container_highest": "#E6E0E9",
            "outline": "#79747E", "outline_variant": "#CAC4D0", "inverse_surface": "#322F35", "inverse_on_surface": "#F5EFF7"
        })
}
