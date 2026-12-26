# dcam (working name)

Material 3 camera app for Linux, themed by DMS.

- `spike/`: phase 0 test. `spike/out/` holds test captures and is ignored by git.
- Phase 1 adds the app itself, based on dux-app-starter.

Plan: `~/Documents/Vault/Claude/Projects/Material Camera - Plan.md`

## Phase 0 result

QtMultimedia can preview and take photos but cannot record from the laptop webcam. GStreamer can (`spike/gst_record.sh`), so the app will use GStreamer.
