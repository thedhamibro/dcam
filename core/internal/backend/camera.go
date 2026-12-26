package backend

import (
	"context"
	"fmt"

	"github.com/duxlabs-dev/dux-go/ipc"
)

// The UI process owns the camera, so these commands are forwarded to it as events.
var cameraCommands = []string{"shutter", "mode.toggle", "photo.take", "record.start", "record.stop", "record.toggle"}

// Applies a saved image profile of the current camera: `dcam ipc profile.apply name=Evening`.
func (b *Backend) handleApplyProfile(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	name, given := req.Params["name"]
	if !given || name == "" {
		w.RespondError(req.ID, "missing parameter: name")
		return
	}
	// A name like 2 arrives as a number.
	b.bus.Publish("camera", map[string]any{"action": req.Method, "name": fmt.Sprint(name)})
	w.Respond(req.ID, map[string]any{"ok": true})
}

func (b *Backend) forwardToUI(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	b.bus.Publish("camera", map[string]any{"action": req.Method})
	w.Respond(req.ID, map[string]any{"ok": true})
}
