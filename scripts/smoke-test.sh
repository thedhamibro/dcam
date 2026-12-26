#!/usr/bin/env bash
# Starts an installed dcam on a virtual screen with generated video, then takes a photo and records:
#   smoke-test.sh dcam          or: smoke-test.sh flatpak run io.github.thedhamibro.dcam
# Needs xvfb-run, dbus-run-session and pgrep. It uses the real home folder, so it is meant for throwaway machines.
set -euo pipefail

if [ -z "${DCAM_SMOKE:-}" ]; then
    export DCAM_SMOKE=1 DCAM_TEST_SOURCE=1
    export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-$(mktemp -d)}
    exec dbus-run-session -- xvfb-run -a -s "-screen 0 1280x800x24" "$0" "$@"
fi

photos=$HOME/Pictures/Camera videos=$HOME/Videos/Camera
count() { find "$1" -name "$2" -size +1k 2>/dev/null | wc -l; }
until_true() {
    for _ in $(seq 60); do
        if "$@"; then return; fi
        sleep 1
    done
    echo "gave up waiting for: $*" >&2
    cat /tmp/dcam-smoke.log >&2
    exit 1
}
photo() { "$@" ipc photo.take >/dev/null 2>&1; sleep 1; [ "$(count "$photos" '*.jpg')" -gt 0 ]; }
video() { [ "$(count "$videos" '*.mp4')" -gt 0 ]; }

"$@" run >/tmp/dcam-smoke.log 2>&1 &
until_true photo "$@"
echo "photo: ok"

"$@" ipc record.start
sleep 5
"$@" ipc record.stop
until_true video
sleep 2
grep -qa moov "$(find "$videos" -name '*.mp4' | head -1)"
echo "video: ok"

"$@" >/dev/null 2>&1 &
sleep 4
copies=$(pgrep -fc 'dcam qs -p' || true)
[ "$copies" = 1 ] || { echo "second start left $copies copies running" >&2; pgrep -fa dcam >&2; exit 1; }
echo "second start: ok"

ls -l "$photos" "$videos"
grep -E 'WARN|ERROR' /tmp/dcam-smoke.log | head -20 || true
"$@" kill >/dev/null 2>&1 || pkill -f 'dcam qs -p' || true
