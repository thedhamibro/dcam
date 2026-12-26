package backend

import (
	"bufio"
	"context"
	"encoding/json"
	"net"
	"testing"

	"github.com/duxlabs-dev/dux-go/ipc"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
)

func startBackend(t *testing.T) *Backend {
	t.Helper()
	t.Setenv("XDG_RUNTIME_DIR", t.TempDir())
	b, err := Start(context.Background(), "dcam", "test")
	require.NoError(t, err)
	t.Cleanup(b.Close)
	return b
}

func call(t *testing.T, b *Backend, method string, params map[string]any) map[string]any {
	t.Helper()
	client, err := ipc.Dial(b.SocketPath())
	require.NoError(t, err)
	defer client.Close()

	resp, err := client.Call(ipc.Request{ID: 1, Method: method, Params: params})
	require.NoError(t, err)
	require.Empty(t, resp.Error)
	result, ok := (*resp.Result).(map[string]any)
	require.True(t, ok)
	return result
}

func TestCameraCommandsReachTheUI(t *testing.T) {
	b := startBackend(t)

	conn, err := net.Dial("unix", b.SocketPath())
	require.NoError(t, err)
	defer conn.Close()
	lines := bufio.NewScanner(conn)
	require.True(t, lines.Scan(), "capabilities line")
	_, err = conn.Write([]byte(`{"id":1,"method":"subscribe","params":{"topics":["camera"]}}` + "\n"))
	require.NoError(t, err)
	require.True(t, lines.Scan(), "subscribe response")

	for _, command := range cameraCommands {
		call(t, b, command, nil)
		require.True(t, lines.Scan(), "camera event")
		var event struct {
			Event string `json:"event"`
			Data  struct {
				Action string `json:"action"`
			} `json:"data"`
		}
		require.NoError(t, json.Unmarshal(lines.Bytes(), &event))
		assert.Equal(t, "camera", event.Event)
		assert.Equal(t, command, event.Data.Action)
	}
}

func TestProfileApplySendsTheName(t *testing.T) {
	b := startBackend(t)

	conn, err := net.Dial("unix", b.SocketPath())
	require.NoError(t, err)
	defer conn.Close()
	lines := bufio.NewScanner(conn)
	require.True(t, lines.Scan(), "capabilities line")
	_, err = conn.Write([]byte(`{"id":1,"method":"subscribe","params":{"topics":["camera"]}}` + "\n"))
	require.NoError(t, err)
	require.True(t, lines.Scan(), "subscribe response")

	// The command line sends a name made of digits as a number.
	for given, want := range map[any]string{"Evening": "Evening", 2: "2"} {
		call(t, b, "profile.apply", map[string]any{"name": given})
		require.True(t, lines.Scan(), "camera event")
		assert.Contains(t, lines.Text(), `"name":"`+want+`"`)
	}
}

func TestProfileApplyNeedsAName(t *testing.T) {
	b := startBackend(t)

	client, err := ipc.Dial(b.SocketPath())
	require.NoError(t, err)
	defer client.Close()

	resp, err := client.Call(ipc.Request{ID: 1, Method: "profile.apply"})
	require.NoError(t, err)
	assert.Contains(t, resp.Error, "missing parameter")
}

func TestUnknownMethodIsAnError(t *testing.T) {
	b := startBackend(t)

	client, err := ipc.Dial(b.SocketPath())
	require.NoError(t, err)
	defer client.Close()

	resp, err := client.Call(ipc.Request{ID: 1, Method: "nope"})
	require.NoError(t, err)
	assert.Contains(t, resp.Error, "unknown method")
}
