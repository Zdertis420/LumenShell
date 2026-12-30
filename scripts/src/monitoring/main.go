// monitoring is a short-lived, read-only local system measurement helper.
package main

import (
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"math"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"time"
)

type sampleRequest struct {
	Metric   string `json:"metric"`
	SourceID string `json:"sourceId"`
}

type request struct {
	Protocol int             `json:"protocol"`
	Domains  []string        `json:"domains"`
	Group    string          `json:"group"`
	Requests []sampleRequest `json:"requests"`
	Previous *cpuBaseline    `json:"previous"`
	BudgetMs int             `json:"budgetMs"`
}

type source struct {
	ID          string   `json:"id"`
	Label       string   `json:"label"`
	DeviceID    string   `json:"deviceId,omitempty"`
	Provider    string   `json:"provider"`
	Metrics     []string `json:"metrics"`
	Association string   `json:"association"`
	Rank        int      `json:"rank"`
	Group       string   `json:"group"`
	Unit        string   `json:"unit,omitempty"`
	Readable    *bool    `json:"readable,omitempty"`
	Path        string   `json:"-"`
}

type measurement struct {
	Metric      string   `json:"metric"`
	SourceID    string   `json:"sourceId"`
	SourceLabel string   `json:"sourceLabel"`
	State       string   `json:"state"`
	Value       *float64 `json:"value"`
	Unit        string   `json:"unit"`
	Total       *float64 `json:"total"`
	ObservedAt  *int64   `json:"observedAtMs"`
	Reason      string   `json:"reason,omitempty"`
	Detail      string   `json:"detail,omitempty"`
}

type collector struct{ sys, proc string }

func ptr[T any](v T) *T { return &v }

func unit(metric string) string {
	switch metric {
	case "cpu-temperature", "gpu-temperature":
		return "celsius"
	case "cpu-fan", "gpu-fan":
		return "rpm"
	case "ram", "swap", "disk":
		return "bytes"
	default:
		return "percent"
	}
}

func unavailable(req sampleRequest, reason string) measurement {
	return measurement{Metric: req.Metric, SourceID: req.SourceID, SourceLabel: req.SourceID, State: "unavailable", Unit: unit(req.Metric), Reason: reason}
}

func available(req sampleRequest, label, units string, value float64, total *float64) measurement {
	if math.IsNaN(value) || math.IsInf(value, 0) || (units != "celsius" && value < 0) || (units == "celsius" && value < -273.15) || (units == "percent" && value > 100) ||
		(total != nil && (*total < value || *total < 0 || math.IsNaN(*total) || math.IsInf(*total, 0))) {
		return unavailable(req, "invalid_reading")
	}
	return measurement{Metric: req.Metric, SourceID: req.SourceID, SourceLabel: label, State: "available", Value: ptr(value), Unit: units, Total: total, ObservedAt: ptr(time.Now().UnixMilli())}
}

func contains(list []string, value string) bool {
	for _, item := range list {
		if item == value {
			return true
		}
	}
	return false
}

func readText(path string) string {
	b, err := os.ReadFile(path)
	if err != nil {
		return ""
	}
	return strings.TrimSpace(string(b))
}

func reasonFor(err error) string {
	if errors.Is(err, os.ErrPermission) {
		return "permission_denied"
	}
	if errors.Is(err, os.ErrNotExist) {
		return "missing_source"
	}
	return "invalid_reading"
}

func devicePath(path string) string {
	p, err := filepath.EvalSymlinks(path)
	if err != nil {
		return ""
	}
	return p
}

func encodeID(value string) string { return hex.EncodeToString([]byte(value)) }

func validateSample(req request) error {
	if req.Protocol != 1 || len(req.Requests) == 0 || len(req.Requests) > 64 {
		return fmt.Errorf("invalid protocol or request count")
	}
	seen := map[sampleRequest]bool{}
	for _, r := range req.Requests {
		if len(r.SourceID) > 4096 || strings.ContainsRune(r.SourceID, 0) {
			return fmt.Errorf("invalid source")
		}
		valid := false
		switch r.Metric {
		case "cpu-load":
			valid = req.Group == "cpu" && r.SourceID == "system:cpu"
		case "ram", "swap":
			valid = req.Group == "memory" && r.SourceID == "system:"+r.Metric
		case "disk":
			path := strings.TrimPrefix(r.SourceID, "mount:")
			valid = strings.HasPrefix(r.SourceID, "mount:") && filepath.IsAbs(path) && filepath.Clean(path) == path && req.Group == "disk:"+path
		case "cpu-temperature", "cpu-fan", "gpu-temperature", "gpu-fan", "gpu-load":
			valid = strings.HasPrefix(r.SourceID, "sensor:") && req.Group == r.SourceID && r.Metric != "gpu-load"
			if strings.HasPrefix(r.Metric, "gpu-") && strings.HasPrefix(r.SourceID, "gpu:") {
				valid = req.Group == r.SourceID+":drm" || req.Group == r.SourceID+":nvidia" || req.Group == r.SourceID+":intel"
			}
		}
		if !valid {
			return fmt.Errorf("invalid metric/source/group combination")
		}
		if seen[r] {
			return fmt.Errorf("duplicate measurement request")
		}
		seen[r] = true
	}
	return nil
}

func (c collector) discover(domains []string) map[string]any {
	sources := []source{}
	var sensors []source
	if len(domains) == 0 || contains(domains, "cpu-sensors") || contains(domains, "gpus") {
		sensors = c.sensors()
	}
	if len(domains) == 0 || contains(domains, "cpu-sensors") {
		for _, s := range sensors {
			if s.Association != "gpu" {
				sources = append(sources, s)
			}
		}
	}
	var defaultGPU any
	if len(domains) == 0 || contains(domains, "gpus") {
		for _, g := range c.gpus() {
			sources = append(sources, g)
			has := len(g.Metrics) > 0
			for _, s := range sensors {
				if s.DeviceID == g.ID {
					sources = append(sources, s)
					has = has || s.Readable == nil || *s.Readable
				}
			}
			if defaultGPU == nil && has {
				defaultGPU = g.ID
			}
		}
		for _, s := range sensors {
			if s.Association == "shared" && s.Unit == "rpm" && !contains(domains, "cpu-sensors") && len(domains) != 0 {
				sources = append(sources, s)
			}
		}
	}
	if len(domains) == 0 || contains(domains, "mounts") {
		for _, m := range c.mounts() {
			if localMount(m) {
				sources = append(sources, source{ID: "mount:" + m.Path, Label: m.Path, Provider: "filesystem", Metrics: []string{"disk"}, Association: "system", Group: "disk:" + m.Path, Unit: "bytes"})
			}
		}
	}
	sort.Slice(sources, func(i, j int) bool { return sources[i].ID < sources[j].ID })
	return map[string]any{"sources": sources, "defaultGpuId": defaultGPU}
}

func (c collector) sample(req request) map[string]any {
	results := []measurement{}
	sensorResults := map[string]measurement{}
	var prior *cpuBaseline
	var memory map[string]uint64
	var sensors, gpus []source
	var nvidia []nvidiaReading
	var intel *float64
	switch {
	case req.Group == "memory":
		memory = parseMemory(readText(filepath.Join(c.proc, "meminfo")))
	case strings.HasPrefix(req.Group, "sensor:"):
		sensors = c.sensorsMatching(req.Group)
	case strings.HasPrefix(req.Group, "gpu:"):
		gpus = c.gpus()
		for _, g := range gpus {
			if g.ID != req.Requests[0].SourceID {
				continue
			}
			if req.Group == g.ID+":nvidia" {
				nvidia = c.nvidiaSample(g, req)
			}
			if req.Group == g.ID+":intel" {
				intel = c.intelSample(g, req.BudgetMs)
			}
		}
	}
	for _, r := range req.Requests {
		m := unavailable(r, "missing_source")
		switch {
		case req.Group == "cpu":
			m, prior = c.cpuSample(r, req.Previous)
		case req.Group == "memory":
			m = memoryResult(r, memory)
		case strings.HasPrefix(req.Group, "disk:"):
			m = c.diskSample(r, strings.TrimPrefix(r.SourceID, "mount:"))
		case strings.HasPrefix(req.Group, "sensor:"):
			for _, s := range sensors {
				if s.ID == r.SourceID && contains(s.Metrics, r.Metric) {
					if observed, exists := sensorResults[s.ID]; exists {
						m = observed
						m.Metric = r.Metric
					} else {
						m = c.readSensor(r, s)
						sensorResults[s.ID] = m
					}
					break
				}
			}
		case strings.HasPrefix(req.Group, "gpu:"):
			for _, g := range gpus {
				if g.ID == r.SourceID && contains(g.Metrics, r.Metric) {
					m = c.gpuSample(r, g, req.Group, nvidia, intel)
					break
				}
			}
		}
		results = append(results, m)
	}
	return map[string]any{"measurements": results, "previous": prior}
}

func main() {
	var req request
	decoder := json.NewDecoder(io.LimitReader(os.Stdin, 1<<20))
	encoder := json.NewEncoder(os.Stdout)
	fail := func(message string) {
		_ = encoder.Encode(map[string]any{"ok": false, "protocol": 1, "error": map[string]string{"code": "bad_input", "message": message}})
	}
	if len(os.Args) != 2 || decoder.Decode(&req) != nil || req.Protocol != 1 {
		fail("invalid request or protocol")
		return
	}
	c := collector{sys: "/sys", proc: "/proc"}
	var data map[string]any
	switch os.Args[1] {
	case "discover":
		for _, d := range req.Domains {
			if !contains([]string{"cpu-sensors", "gpus", "mounts"}, d) {
				fail("invalid discovery domain")
				return
			}
		}
		data = c.discover(req.Domains)
	case "sample":
		if err := validateSample(req); err != nil {
			fail(err.Error())
			return
		}
		data = c.sample(req)
	default:
		fail("unknown operation")
		return
	}
	_ = encoder.Encode(map[string]any{"ok": true, "protocol": 1, "data": data})
}
