package main

import (
	"fmt"
	"math"
	"path/filepath"
	"strconv"
	"strings"
)

type cpuBaseline struct {
	Counters [8]string `json:"counters"`
	CPUCount int       `json:"cpuCount"`
}

func parseCPU(raw string) (*cpuBaseline, error) {
	lines := strings.Split(raw, "\n")
	fields := strings.Fields(lines[0])
	if len(fields) < 9 || fields[0] != "cpu" {
		return nil, fmt.Errorf("invalid CPU counters")
	}
	b := &cpuBaseline{}
	for i := range b.Counters {
		n, err := strconv.ParseUint(fields[i+1], 10, 64)
		if err != nil {
			return nil, err
		}
		b.Counters[i] = strconv.FormatUint(n, 10)
	}
	for _, line := range lines[1:] {
		f := strings.Fields(line)
		if len(f) > 0 && strings.HasPrefix(f[0], "cpu") {
			if _, err := strconv.Atoi(strings.TrimPrefix(f[0], "cpu")); err == nil {
				b.CPUCount++
			}
		}
	}
	if b.CPUCount == 0 {
		return nil, fmt.Errorf("no logical CPUs")
	}
	return b, nil
}

func cpuPercent(a, b *cpuBaseline) (float64, bool) {
	if a == nil || b == nil || a.CPUCount != b.CPUCount {
		return 0, false
	}
	var total, idle uint64
	for i := range b.Counters {
		x, e := strconv.ParseUint(a.Counters[i], 10, 64)
		y, f := strconv.ParseUint(b.Counters[i], 10, 64)
		if e != nil || f != nil || y < x || math.MaxUint64-total < y-x {
			return 0, false
		}
		delta := y - x
		total += delta
		if i == 3 || i == 4 {
			idle += delta
		}
	}
	if total == 0 {
		return 0, false
	}
	return float64(total-idle) * 100 / float64(total), true
}

func (c collector) cpuSample(r sampleRequest, prev *cpuBaseline) (measurement, *cpuBaseline) {
	b, err := parseCPU(readText(filepath.Join(c.proc, "stat")))
	if err != nil {
		return unavailable(r, "invalid_reading"), nil
	}
	if p, ok := cpuPercent(prev, b); ok {
		return available(r, "CPU", "percent", p, nil), b
	}
	m := unavailable(r, "initializing")
	m.State = "pending"
	if prev != nil {
		m.Reason = "counter_reset"
	}
	return m, b
}
