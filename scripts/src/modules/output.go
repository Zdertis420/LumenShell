package main

import (
	"context"
	"encoding/json"
	"os/exec"
	"time"
)

// Query only the focused output's name using niri's existing local IPC. A missing
// compositor, no focused output, or an invalid reply gives an empty name.
func runFocusedOutput() {
	ctx, cancel := context.WithTimeout(context.Background(), time.Second)
	defer cancel()
	var output struct {
		Name string `json:"name"`
	}
	data, err := exec.CommandContext(ctx, "niri", "msg", "--json", "focused-output").Output()
	if err != nil || len(data) > 65536 || json.Unmarshal(data, &output) != nil || len(output.Name) > 64 {
		output.Name = ""
	}
	succeed(map[string]string{"name": output.Name})
}
