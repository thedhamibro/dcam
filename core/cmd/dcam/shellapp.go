package main

import (
	"context"

	"github.com/duxlabs-dev/dux-go/shellapp"
	"github.com/thedhamibro/dcam/core/internal/backend"
	"github.com/thedhamibro/dcam/core/internal/qtruntimeembed"
	"github.com/thedhamibro/dcam/core/internal/shellembed"
)

const (
	appID     = "dcam"
	envPrefix = "DCAM"
	desktopID = "io.github.thedhamibro.dcam"
)

var shellApp = shellapp.New(shellapp.Config{
	ID:         appID,
	EnvPrefix:  envPrefix,
	QSAppID:    desktopID,
	Version:    Version,
	Embedded:   embeddedShell{},
	QtRuntime:  qtruntimeembed.Extract,
	Boot:       bootBackend,
	ShowMethod: "ui.show",
})

func bootBackend(ctx context.Context) (shellapp.Backend, error) {
	return backend.Start(ctx, appID, Version)
}

type embeddedShell struct{}

func (embeddedShell) Available() bool { return shellembed.Available() }

func (embeddedShell) Extract(baseDir string) (string, error) { return shellembed.Extract(baseDir) }

func (embeddedShell) Prune(baseDir, keep string) { shellembed.Prune(baseDir, keep) }
