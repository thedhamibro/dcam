package backend

import (
	"context"

	"github.com/duxlabs-dev/dux-go/ipc"
)

// The UI process owns the camera, so these commands are forwarded to it as events.
var cameraCommands = []string{"shutter", "mode.toggle", "photo.take", "record.start", "record.stop", "record.toggle"}

func (b *Backend) forwardToUI(_ context.Context, w *ipc.ConnWriter, req ipc.Request, _ *ipc.Subscriber) {
	b.bus.Publish("camera", map[string]any{"action": req.Method})
	w.Respond(req.ID, map[string]any{"ok": true})
}
