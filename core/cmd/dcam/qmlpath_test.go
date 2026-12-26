package main

import (
	"os"
	"path/filepath"
	"testing"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
)

func TestFindCameraModule(t *testing.T) {
	root := t.TempDir()
	exeDir := filepath.Join(root, "bin")
	assert.Empty(t, findCameraModule(exeDir))

	add := func(parts ...string) string {
		dir := filepath.Join(append([]string{root}, parts...)...)
		require.NoError(t, os.MkdirAll(filepath.Join(dir, "Dcam", "Camera"), 0o755))
		require.NoError(t, os.WriteFile(filepath.Join(dir, "Dcam", "Camera", "qmldir"), nil, 0o644))
		return dir
	}
	build := add("build", "camera", "qml")
	assert.Equal(t, build, findCameraModule(exeDir))
	installed := add("lib", "dcam", "qml")
	assert.Equal(t, installed, findCameraModule(exeDir), "an installed module wins")
}
