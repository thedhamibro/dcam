package main

import (
	"os"
	"path/filepath"
)

const qmlPathVar = "QML_IMPORT_PATH"

// addCameraModule puts the native Dcam.Camera module on Qt's import path. The UI runs in a child
// process, which inherits the variable.
func addCameraModule() {
	exe, err := os.Executable()
	if err != nil {
		return
	}
	dir := findCameraModule(filepath.Dir(exe))
	if dir == "" {
		return
	}
	if current := os.Getenv(qmlPathVar); current != "" {
		dir += string(os.PathListSeparator) + current
	}
	_ = os.Setenv(qmlPathVar, dir)
}

func findCameraModule(exeDir string) string {
	for _, dir := range []string{
		filepath.Join(exeDir, "..", "lib", appID, "qml"),
		filepath.Join(exeDir, "..", "build", "camera", "qml"),
	} {
		if info, err := os.Stat(filepath.Join(dir, "Dcam", "Camera", "qmldir")); err == nil && info.Mode().IsRegular() {
			return filepath.Clean(dir)
		}
	}
	return ""
}
