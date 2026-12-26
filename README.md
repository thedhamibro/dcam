# dcam (working name)

Material 3 camera app for Linux, themed by DMS. Early work: preview, photos and recording. The full UI comes later.

| Path | What it is |
|---|---|
| `camera/` | C++ QML module `Dcam.Camera`: GStreamer capture and recording |
| `core/` | Go launcher, backend and `dcam ipc` commands |
| `quickshell/` | The QML UI |
| `dux-qml-common/`, `dux-qt-runtime/` | Submodules from Dux Labs |
| `spike/` | Phase 0 tests. `spike/out/` holds captures and is ignored by git |

## Run

Needs Go, CMake, Ninja, Qt 6.8+ with QtMultimedia, dux-qt-runtime, and GStreamer with the good, bad, libav and VA plugins.

```sh
git submodule update --init
make run                          # hot reload from quickshell/
make && core/bin/dcam             # release build, UI embedded
core/bin/dcam ipc record.toggle   # also record.start, record.stop, photo.take
```

Photos go to `~/Pictures/Camera`, videos to `~/Videos/Camera`.

| Variable | Use |
|---|---|
| `DCAM_DEVICE` | Use this camera, for example `/dev/video2` |
| `DCAM_PHOTO_DIR`, `DCAM_VIDEO_DIR` | Save somewhere else |
| `DCAM_TEST_SOURCE=1` | Generated video and audio instead of the webcam and mic |

## Colours

First match wins: DMS (`~/.cache/dms/dms-colors.json`), your own matugen JSON (`~/.config/dcam/matugen-theme.json`), then a built-in Material palette.

Based on [dux-app-starter](https://github.com/duxlabs-dev/dux-app-starter) (MIT).
