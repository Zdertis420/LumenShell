package main

import (
	"context"
	"encoding/json"
	"io"
	"os/exec"
	"strings"
	"syscall"
)

func intelBusy(sample map[string]any) (float64, bool) {
	engines, _ := sample["engines"].(map[string]any)
	var sum float64
	count := 0
	for name, raw := range engines {
		if !strings.HasPrefix(name, "Render/3D") {
			continue
		}
		values, _ := raw.(map[string]any)
		busy, ok := values["busy"].(float64)
		if !ok || busy < 0 || busy > 100 {
			continue
		}
		if name == "Render/3D" {
			return busy, true
		}
		sum += busy
		count++
	}
	if count == 0 {
		return 0, false
	}
	return sum / float64(count), true
}

func (c collector) intelSample(g source, budget int) *float64 {
	ctx, cancel := context.WithTimeout(context.Background(), childBudget(budget))
	defer cancel()
	cmd := exec.CommandContext(ctx, "intel_gpu_top", "-J", "-s", "250", "-d", "sys:"+g.Path, "-o", "-")
	cmd.SysProcAttr = &syscall.SysProcAttr{Pdeathsig: syscall.SIGKILL}
	cmd.Env = append(cmd.Environ(), "LC_ALL=C")
	pipe, err := cmd.StdoutPipe()
	if err != nil || cmd.Start() != nil {
		return nil
	}
	defer func() {
		cancel()
		_ = cmd.Wait()
	}()
	decoder := json.NewDecoder(io.LimitReader(pipe, 1<<20))
	token, err := decoder.Token()
	if err != nil || token != json.Delim('[') {
		return nil
	}
	for i := 0; i < 2; i++ {
		var sample map[string]any
		if decoder.Decode(&sample) != nil {
			return nil
		}
		if i == 1 {
			if p, ok := intelBusy(sample); ok {
				return ptr(p)
			}
		}
	}
	return nil
}
