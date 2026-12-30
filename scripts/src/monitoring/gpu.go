package main

import (
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"
)

var pciID = regexp.MustCompile(`^[0-9a-fA-F]{4}:[0-9a-fA-F]{2}:[0-9a-fA-F]{2}\.[0-7]$`)
var cardName = regexp.MustCompile(`^card[0-9]+$`)

func (c collector) gpuDeviceID(device string) string {
	if device == "" {
		return ""
	}
	if pciID.MatchString(filepath.Base(device)) && strings.HasPrefix(readText(filepath.Join(device, "class")), "0x03") {
		return "gpu:pci:" + strings.ToLower(filepath.Base(device))
	}
	if entries, err := os.ReadDir(filepath.Join(device, "drm")); err == nil {
		for _, e := range entries {
			if cardName.MatchString(e.Name()) {
				rel, _ := filepath.Rel(c.sys, device)
				return "gpu:device:" + encodeID(rel)
			}
		}
	}
	return ""
}

func (c collector) gpus() []source {
	devices := map[string]string{}
	cards, _ := os.ReadDir(filepath.Join(c.sys, "class/drm"))
	for _, card := range cards {
		if cardName.MatchString(card.Name()) {
			device := devicePath(filepath.Join(c.sys, "class/drm", card.Name(), "device"))
			if id := c.gpuDeviceID(device); id != "" {
				devices[id] = device
			}
		}
	}
	// NVIDIA can expose a PCI graphics device before a DRM card is present.
	pci, _ := os.ReadDir(filepath.Join(c.sys, "bus/pci/devices"))
	for _, e := range pci {
		path := filepath.Join(c.sys, "bus/pci/devices", e.Name())
		if !strings.HasPrefix(readText(filepath.Join(path, "class")), "0x03") {
			continue
		}
		device := devicePath(path)
		if device != "" && readText(filepath.Join(device, "vendor")) == "0x10de" {
			if id := c.gpuDeviceID(device); id != "" {
				devices[id] = device
			}
		}
	}
	result := []source{}
	hasNvidia := false
	for id, device := range devices {
		s := source{ID: id, Label: filepath.Base(device), Association: "gpu", DeviceID: id, Provider: "drm", Group: id + ":drm", Path: device, Metrics: []string{}}
		if _, err := os.Stat(filepath.Join(device, "gpu_busy_percent")); err == nil {
			s.Metrics = append(s.Metrics, "gpu-load")
		}
		vendor := readText(filepath.Join(device, "vendor"))
		if vendor == "0x10de" {
			hasNvidia = true
			if _, err := exec.LookPath("nvidia-smi"); err == nil {
				s.Provider, s.Group = "nvidia", id+":nvidia"
				s.Metrics = []string{"gpu-load", "gpu-temperature", "gpu-fan"}
				s.Label = "NVIDIA " + s.Label
			}
		}
		if vendor == "0x8086" && len(s.Metrics) == 0 {
			if _, err := exec.LookPath("intel_gpu_top"); err == nil {
				s.Provider, s.Group = "intel", id+":intel"
				s.Metrics = []string{"gpu-load"}
				s.Label = "Intel " + s.Label
			}
		}
		if vendor == "0x1002" {
			s.Label = "AMD " + s.Label
		}
		result = append(result, s)
	}
	// Some systems expose NVIDIA through its device interface without a DRM or
	// PCI graphics card entry. Only probe the optional tool when that interface exists.
	if !hasNvidia {
		if _, err := os.Stat("/dev/nvidiactl"); err == nil {
			if _, err := exec.LookPath("nvidia-smi"); err == nil {
				columns := []string{"pci.bus_id", "uuid", "name"}
				if raw, err := boundedCommand("nvidia-smi", []string{"--query-gpu=" + strings.Join(columns, ","), "--format=csv,noheader,nounits"}, 1000); err == nil {
					for _, row := range parseNvidiaFields(strings.NewReader(string(raw)), columns) {
						if _, exists := devices[row.ID]; !exists {
							result = append(result, source{ID: row.ID, DeviceID: row.ID, Label: row.Name, Provider: "nvidia", Group: row.ID + ":nvidia", Association: "gpu", Metrics: []string{"gpu-load", "gpu-temperature", "gpu-fan"}})
						}
					}
				}
			}
		}
	}
	sort.Slice(result, func(i, j int) bool { return result[i].ID < result[j].ID })
	return result
}

func (c collector) gpuSample(r sampleRequest, g source, group string, nvidia []nvidiaReading, intel *float64) measurement {
	if group != g.Group {
		return unavailable(r, "unsupported")
	}
	switch g.Provider {
	case "drm":
		value, err := strconv.ParseFloat(readText(filepath.Join(g.Path, "gpu_busy_percent")), 64)
		if err != nil {
			return unavailable(r, "invalid_reading")
		}
		return available(r, g.Label, "percent", value, nil)
	case "nvidia":
		for _, row := range nvidia {
			if row.ID != g.ID {
				continue
			}
			var value *float64
			units := unit(r.Metric)
			switch r.Metric {
			case "gpu-load":
				value = row.Load
			case "gpu-temperature":
				value = row.Temperature
			case "gpu-fan":
				value, units = row.Fan, "fan-percent"
			}
			if value != nil {
				m := available(r, row.Name, units, *value, nil)
				if units == "fan-percent" {
					m.Detail = "target fan speed"
				}
				return m
			}
		}
	case "intel":
		if intel != nil {
			m := available(r, g.Label, "percent", *intel, nil)
			m.Detail = "Render/3D busy"
			return m
		}
	}
	return unavailable(r, "provider_unavailable")
}
