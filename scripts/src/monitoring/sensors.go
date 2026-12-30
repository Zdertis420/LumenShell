package main

import (
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"syscall"
)

var sensorInput = regexp.MustCompile(`^(temp|fan)[0-9]+_input$`)

func (c collector) sensors() []source {
	return c.sensorsMatching("")
}

func (c collector) sensorsMatching(filter string) []source {
	result := []source{}
	entries, _ := os.ReadDir(filepath.Join(c.sys, "class/hwmon"))
	for _, entry := range entries {
		path := devicePath(filepath.Join(c.sys, "class/hwmon", entry.Name()))
		if path == "" {
			continue
		}
		name := readText(filepath.Join(path, "name"))
		if name == "" {
			continue
		}
		device := devicePath(filepath.Join(path, "device"))
		if device == "" {
			device = filepath.Dir(filepath.Dir(path))
		}
		rel, err := filepath.Rel(c.sys, device)
		if err != nil || strings.HasPrefix(rel, "..") {
			continue
		}
		// A virtual device can be identified by its driver only if its channel is unique.
		if strings.HasPrefix(rel, "devices/virtual/hwmon") {
			rel = "virtual"
		}
		prefix := "sensor:" + encodeID(rel) + ":" + encodeID(name) + ":"
		if filter != "" && !strings.HasPrefix(filter, prefix) {
			continue
		}
		gpu := c.gpuDeviceID(device)
		files, _ := os.ReadDir(path)
		for _, file := range files {
			if !sensorInput.MatchString(file.Name()) {
				continue
			}
			channel := strings.TrimSuffix(file.Name(), "_input")
			label := readText(filepath.Join(path, channel+"_label"))
			id := prefix + channel
			if filter != "" && filter != id {
				continue
			}
			s := source{ID: id, Label: strings.TrimSpace(name + " " + label + " " + channel), Provider: "hwmon", Association: "shared", Group: id, Path: filepath.Join(path, file.Name()), Rank: 100}
			if strings.HasPrefix(channel, "fan") {
				s.Unit = "rpm"
				s.Metrics = []string{"cpu-fan", "gpu-fan"}
				if strings.Contains(strings.ToLower(label), "cpu") {
					s.Association = "cpu"
					s.Rank = 10
				}
			} else {
				s.Unit = "celsius"
				if contains([]string{"coretemp", "k10temp", "zenpower", "cpu_thermal", "peci_cputemp"}, name) || strings.Contains(strings.ToLower(label), "cpu") {
					s.Association = "cpu"
					s.Metrics = []string{"cpu-temperature"}
					s.Rank = 50
					if strings.Contains(label, "Package") || strings.EqualFold(label, "Tdie") {
						s.Rank = 0
					} else if strings.EqualFold(label, "Tctl") {
						s.Rank = 20
					}
				}
			}
			if gpu != "" {
				s.Association = "gpu"
				s.DeviceID = gpu
				s.Rank = 20
				if s.Unit == "rpm" {
					s.Metrics = []string{"gpu-fan"}
				} else {
					s.Metrics = []string{"gpu-temperature"}
					if strings.EqualFold(label, "edge") || strings.EqualFold(label, "core") {
						s.Rank = 0
					}
				}
			}
			if len(s.Metrics) > 0 {
				s.Readable = ptr(syscall.Access(s.Path, 4) == nil)
				result = append(result, s)
			}
		}
	}
	zones, _ := os.ReadDir(filepath.Join(c.sys, "class/thermal"))
	for _, zone := range zones {
		if !strings.HasPrefix(zone.Name(), "thermal_zone") {
			continue
		}
		dir := filepath.Join(c.sys, "class/thermal", zone.Name())
		name := readText(filepath.Join(dir, "type"))
		if !strings.Contains(strings.ToLower(name), "cpu") && !strings.Contains(strings.ToLower(name), "x86_pkg") {
			continue
		}
		id := "sensor:thermal:" + encodeID(name) + ":temp"
		if filter != "" && filter != id {
			continue
		}
		path := filepath.Join(dir, "temp")
		result = append(result, source{ID: id, Label: name, Provider: "thermal", Metrics: []string{"cpu-temperature"}, Association: "cpu", Rank: 80, Group: id, Unit: "celsius", Path: path, Readable: ptr(syscall.Access(path, 4) == nil)})
	}
	byID := map[string]source{}
	ambiguous := map[string]bool{}
	for _, s := range result {
		if previous, exists := byID[s.ID]; exists && previous.Path != s.Path {
			ambiguous[s.ID] = true
		}
		byID[s.ID] = s
	}
	unique := []source{}
	for id, s := range byID {
		if ambiguous[id] {
			s.Path = ""
			s.Readable = ptr(false)
			s.Label = "Ambiguous " + s.Label
		}
		unique = append(unique, s)
	}
	sort.Slice(unique, func(i, j int) bool { return unique[i].ID < unique[j].ID })
	return unique
}

func (c collector) readSensor(r sampleRequest, s source) measurement {
	if s.Path == "" {
		return unavailable(r, "ambiguous_source")
	}
	prefix := strings.TrimSuffix(s.Path, "_input")
	if readText(prefix+"_fault") == "1" || readText(prefix+"_enable") == "0" {
		return unavailable(r, "invalid_reading")
	}
	raw, err := os.ReadFile(s.Path)
	if err != nil {
		return unavailable(r, reasonFor(err))
	}
	value, err := strconv.ParseInt(strings.TrimSpace(string(raw)), 10, 64)
	if err != nil {
		return unavailable(r, "invalid_reading")
	}
	v := float64(value)
	if s.Unit == "celsius" {
		v /= 1000
	}
	m := available(r, s.Label, s.Unit, v, nil)
	if s.Unit == "celsius" && strings.Contains(s.Label, "Tctl") {
		m.Detail = "CPU control temperature (Tctl)"
	}
	return m
}
