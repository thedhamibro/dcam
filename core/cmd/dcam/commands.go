package main

import (
	"fmt"
	"os"

	"github.com/duxlabs-dev/dux-go/ipc"
	"github.com/spf13/cobra"
)

var rootCmd = &cobra.Command{
	Use:           appID,
	Short:         "Camera",
	Long:          "Without arguments " + appID + " shows its window and starts the app first when it is not running.",
	Args:          cobra.NoArgs,
	SilenceErrors: true,
	SilenceUsage:  true,
	PreRunE:       shellApp.ResolveConfig,
	RunE: func(*cobra.Command, []string) error {
		if os.Getenv("FLATPAK_ID") != "" && showRunning() {
			return nil
		}
		return shellApp.CallOrLaunch("ui.show", nil)
	},
}

var versionCmd = &cobra.Command{
	Use:   "version",
	Short: "Show version information",
	Run: func(*cobra.Command, []string) {
		fmt.Printf("%s %s (commit %s, built %s)\n", appID, Version, Commit, BuildTime)
	},
}

// showRunning shows the window of a copy that already runs. Every Flatpak launch gets its own process
// numbers, so shellapp cannot see the first copy and would start another one, without a camera to use.
func showRunning() bool {
	socketPath, err := ipc.FindRunningSocket(appID)
	if err != nil {
		return false
	}
	client, err := ipc.Dial(socketPath)
	if err != nil {
		return false
	}
	defer client.Close()
	resp, err := client.Call(ipc.Request{ID: 1, Method: "ui.show"})
	return err == nil && resp.Error == ""
}

func init() {
	rootCmd.PersistentFlags().StringVarP(shellApp.CustomConfigVar(), "config", "c", "", "Path to a UI config dir (containing shell.qml) to use instead of the embedded UI (env: "+envPrefix+"_SHELL_DIR)")

	rootCmd.AddCommand(versionCmd)
	rootCmd.AddCommand(ipcCmd)
	rootCmd.AddCommand(shellApp.Commands()...)
}
