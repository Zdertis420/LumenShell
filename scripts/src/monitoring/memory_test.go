package main

import "testing"

func TestMemoryAndSwap(t *testing.T) {
	m := parseMemory("MemTotal: 1024 kB\nMemAvailable: 512 kB\nSwapTotal: 0 kB\nSwapFree: 0 kB\n")
	ram := memoryResult(sampleRequest{Metric: "ram", SourceID: "system:ram"}, m)
	swap := memoryResult(sampleRequest{Metric: "swap", SourceID: "system:swap"}, m)
	if ram.Value == nil || *ram.Value != 512*1024 || ram.Total == nil || *ram.Total != 1024*1024 {
		t.Fatalf("%+v", ram)
	}
	if swap.State != "disabled" {
		t.Fatalf("%+v", swap)
	}
	m = parseMemory("SwapTotal: 1 kB\nSwapFree: 0 kB\n")
	swap = memoryResult(sampleRequest{Metric: "swap", SourceID: "system:swap"}, m)
	if swap.State != "available" || swap.Value == nil || *swap.Value != 0 {
		t.Fatalf("%+v", swap)
	}
}

func TestMemoryPartialAndInvalid(t *testing.T) {
	ram := sampleRequest{Metric: "ram", SourceID: "system:ram"}
	swap := sampleRequest{Metric: "swap", SourceID: "system:swap"}
	values := parseMemory("MemAvailable: 8 kB\nSwapTotal: 18446744073709551615 kB\nSwapFree: invalid kB\n")
	if m := memoryResult(ram, values); m.State != "available" || m.Total != nil || m.Value == nil || *m.Value != 8192 {
		t.Fatalf("partial memory: %+v", m)
	}
	if m := memoryResult(swap, values); m.State != "unavailable" || m.Value != nil {
		t.Fatalf("invalid swap: %+v", m)
	}
	if m := memoryResult(ram, parseMemory("MemTotal: 1 kB\nMemAvailable: 2 kB\n")); m.State != "unavailable" {
		t.Fatalf("invalid capacity: %+v", m)
	}
}
