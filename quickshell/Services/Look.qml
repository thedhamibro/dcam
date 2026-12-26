pragma Singleton

import QtQuick
import Quickshell
import Dcam.Camera
import qs.Common

// Image controls of the current camera, what the user changed, and saved profiles.
Singleton {
    id: root

    readonly property string card: controls.card
    readonly property var values: controls.values
    readonly property var inactive: controls.inactive
    readonly property var items: controls.items
    readonly property var profiles: Prefs.forCamera(card).profiles ?? []

    // Friendly names, in the order they are shown. Controls not listed here go under Other with the driver's name.
    readonly property var groups: [
        {
            "title": "Light",
            "keys": {
                "brightness": "Brightness",
                "contrast": "Contrast",
                "gamma": "Gamma",
                "gain": "Gain",
                "backlight_compensation": "Backlight compensation"
            }
        },
        {
            "title": "Exposure",
            "keys": {
                "auto_exposure": "Automatic exposure",
                "exposure_time_absolute": "Exposure time",
                "exposure_dynamic_framerate": "Keep frame rate steady"
            }
        },
        {
            "title": "Colour",
            "keys": {
                "white_balance_automatic": "Automatic white balance",
                "white_balance_temperature": "Temperature",
                "saturation": "Saturation",
                "hue": "Hue"
            }
        },
        {
            "title": "Focus and zoom",
            "keys": {
                "focus_automatic_continuous": "Automatic focus",
                "focus_absolute": "Focus",
                "zoom_absolute": "Zoom",
                "pan_absolute": "Pan",
                "tilt_absolute": "Tilt"
            }
        },
        {
            "title": "Detail",
            "keys": {
                "sharpness": "Sharpness",
                "power_line_frequency": "Light flicker filter"
            }
        }
    ]

    // [{title, controls: [item plus label]}], only what this camera has.
    readonly property var sections: {
        const byKey = {};
        for (const item of items)
            byKey[item.key] = item;
        const result = [];
        for (const group of groups) {
            const found = [];
            for (const key in group.keys) {
                if (!byKey[key])
                    continue;
                found.push(Object.assign({
                    "label": group.keys[key]
                }, byKey[key]));
                delete byKey[key];
            }
            if (found.length)
                result.push({
                    "title": group.title,
                    "controls": found
                });
        }
        const rest = Object.values(byKey).map(item => Object.assign({
                "label": item.name
            }, item));
        if (rest.length)
            result.push({
                "title": "Other",
                "controls": rest
            });
        return result;
    }

    // Values that belong to the room or the driver's start-up, not to the look. The driver starts with the frame rate
    // free to drop, although it reports 0 as the default.
    function resetValue(item: var): var {
        if (item.key === "power_line_frequency")
            return undefined;
        return item.key === "exposure_dynamic_framerate" ? 1 : item.default;
    }

    readonly property bool changed: items.some(item => {
        const wanted = resetValue(item);
        return wanted !== undefined && !inactive[item.key] && values[item.key] !== wanted;
    })

    function load(device: string) {
        controls.load(device);
    }

    function clear() {
        controls.clear();
    }

    function set(key: string, value: int) {
        const change = {
            [key]: value
        };
        controls.apply(change);
        Prefs.setForCamera(card, "values", Object.assign({}, Prefs.forCamera(card).values, change));
    }

    function reset() {
        const wanted = {};
        for (const item of items) {
            const value = resetValue(item);
            if (value !== undefined)
                wanted[item.key] = value;
        }
        controls.apply(wanted);
        // The flicker filter is a choice about the room, so it stays.
        const kept = Prefs.forCamera(card).values?.power_line_frequency;
        Prefs.setForCamera(card, "values", kept === undefined ? {} : {
            "power_line_frequency": kept
        });
    }

    // Everything that has an effect now, except the flicker filter.
    function snapshot(): var {
        const result = {};
        for (const item of items)
            if (!inactive[item.key] && item.key !== "power_line_frequency")
                result[item.key] = values[item.key];
        return result;
    }

    function matches(profile: var): bool {
        const now = snapshot();
        const keys = Object.keys(now);
        return keys.length > 0 && keys.every(key => profile.values[key] === now[key]);
    }

    function saveProfile(name: string) {
        const others = profiles.filter(p => p.name !== name);
        Prefs.setForCamera(card, "profiles", others.concat([
            {
                "name": name,
                "values": snapshot()
            }
        ]));
    }

    function removeProfile(name: string) {
        Prefs.setForCamera(card, "profiles", profiles.filter(p => p.name !== name));
    }

    // False when this camera has no profile with that name. Capitals do not matter.
    function applyProfile(name: string): bool {
        const profile = profiles.find(p => p.name === name) ?? profiles.find(p => p.name.toLowerCase() === name.toLowerCase());
        if (!profile)
            return false;
        controls.apply(profile.values);
        Prefs.setForCamera(card, "values", Object.assign({}, Prefs.forCamera(card).values, profile.values));
        return true;
    }

    CameraControls {
        id: controls
        // Webcams forget their settings when they lose power, so put the user's back.
        onLoaded: {
            const mine = Prefs.forCamera(card).values;
            if (card && mine && Object.keys(mine).length)
                apply(mine);
        }
    }
}
