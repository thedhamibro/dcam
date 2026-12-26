# dcam

-- fully vibecoded app --

Material 3 camera app for Linux, themed by DMS. Takes photos, records video, and adjusts the camera's own image controls, with profiles.

![The camera window, with the picture edge to edge and the controls floating over it](docs/main.png)

| Image controls and profiles | Tall windows, while recording |
|---|---|
| <img src="docs/panel.png" width="560" alt="Panel with saved profiles and image sliders"> | <img src="docs/tall.png" width="220" alt="A tall window while recording, controls at the bottom"> |

## What is where

| Path | What it is |
|---|---|
| `camera/` | C++ QML module `Dcam.Camera`: GStreamer capture and recording, V4L2 image controls |
| `core/` | Go launcher, backend and `dcam ipc` commands |
| `quickshell/` | The QML UI |
| `dux-qml-common/`, `dux-qt-runtime/` | Submodules from Dux Labs |
| `packaging/arch/` | PKGBUILD |
| `docs/` | Screenshots |
| `spike/` | Phase 0 tests. `spike/out/` holds captures and is ignored by git |

## Install

Arch and CachyOS:

```sh
cd packaging/arch && makepkg -si
```

It installs `dcam`, the app icon and a desktop entry. Remove it with `sudo pacman -R dcam-git`.

Other distros need the packages listed under "Run from source", then:

```sh
git submodule update --init
make QTRUNTIME=1 && sudo make install   # QTRUNTIME=1 builds in dux-qt-runtime, for distros without that package
```

The first start waits a few seconds for the picture, because GStreamer lists its plugins once for every user.

## Run from source

Needs Go, CMake, Ninja, Python with fontTools, Qt 6.8+ with QtMultimedia, dux-qt-runtime, and GStreamer with the good, bad, libav and VA plugins.

```sh
git submodule update --init
make run                          # hot reload from quickshell/
make && core/bin/dcam             # release build, UI embedded
core/bin/dcam ipc record.toggle   # also record.start, record.stop, photo.take, shutter, mode.toggle
core/bin/dcam ipc profile.apply name=Evening
```

| Key | Action |
|---|---|
| Space, Enter | Shutter |
| V | Photo or video |
| T, F, G, M | Timer, screen flash, grid, mirror |
| S | Image controls and settings |
| Esc | Cancel the timer, close the panel, or close the app |

Photos go to `~/Pictures/Camera`, videos to `~/Videos/Camera`. Settings are in `~/.config/dcam/settings.json`, with image values and profiles kept per camera.

A Hyprland keybind, while the app is open: `bind = SUPER, F9, exec, dcam ipc photo.take`

Image controls live in the camera, so other apps see them too until the camera loses power. The app puts them back when it opens.

| Variable | Use |
|---|---|
| `DCAM_DEVICE` | Use this camera, for example `/dev/video2` |
| `DCAM_PHOTO_DIR`, `DCAM_VIDEO_DIR` | Save somewhere else |
| `DCAM_REDUCE_MOTION=1` | Turn movement off |
| `DCAM_TEST_SOURCE=1` | Generated video and audio instead of the webcam and mic |

## Colours

First match wins: DMS (`~/.cache/dms/dms-colors.json`), your own matugen JSON (`~/.config/dcam/matugen-theme.json`), then a built-in Material palette.

Based on [dux-app-starter](https://github.com/duxlabs-dev/dux-app-starter) (MIT).
