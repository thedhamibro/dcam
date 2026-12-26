package main

import (
	"os"

	"github.com/duxlabs-dev/dux-go/log"
	"github.com/duxlabs-dev/dux-go/qtruntime"
	"github.com/thedhamibro/dcam/core/internal/qtruntimeembed"
)

var (
	Version   = "dev"
	BuildTime = "unknown"
	Commit    = "unknown"
)

func main() {
	log.SetEnvPrefix(envPrefix)
	addCameraModule()
	qtruntime.MaybeRunAndExit(qtruntimeembed.Extract)
	if err := rootCmd.Execute(); err != nil {
		log.Errorf("%v", err)
		os.Exit(1)
	}
}
