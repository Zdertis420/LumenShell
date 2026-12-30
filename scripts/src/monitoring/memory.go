package main

import (
	"math"
	"strconv"
	"strings"
)

func parseMemory(raw string) map[string]uint64 {
	out := map[string]uint64{}
	for _, line := range strings.Split(raw, "\n") {
		f := strings.Fields(line)
		if len(f) != 3 || f[2] != "kB" {
			continue
		}
		key := strings.TrimSuffix(f[0], ":")
		if !contains([]string{"MemTotal", "MemAvailable", "SwapTotal", "SwapFree"}, key) {
			continue
		}
		n, err := strconv.ParseUint(f[1], 10, 64)
		if err == nil && n <= math.MaxUint64/1024 {
			out[key] = n * 1024
		}
	}
	return out
}

func memoryResult(r sampleRequest, values map[string]uint64) measurement {
	totalKey, freeKey, label := "MemTotal", "MemAvailable", "RAM"
	if r.Metric == "swap" {
		totalKey, freeKey, label = "SwapTotal", "SwapFree", "Swap"
	}
	total, hasTotal := values[totalKey]
	if r.Metric == "swap" && hasTotal && total == 0 {
		m := unavailable(r, "no_swap")
		m.State = "disabled"
		m.Total = ptr(float64(0))
		m.SourceLabel = label
		return m
	}
	free, hasFree := values[freeKey]
	if !hasFree {
		return unavailable(r, "invalid_reading")
	}
	var capacity *float64
	if hasTotal {
		capacity = ptr(float64(total))
	}
	return available(r, label, "bytes", float64(free), capacity)
}
