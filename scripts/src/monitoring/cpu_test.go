package main

import "testing"

func TestCPUCounterMath(t *testing.T) {
	a, err := parseCPU("cpu  100 0 30 100 10 0 0 0 20 0\ncpu0 0\n")
	if err != nil {
		t.Fatal(err)
	}
	b, err := parseCPU("cpu  140 0 40 140 20 0 0 0 40 0\ncpu0 0\n")
	if err != nil {
		t.Fatal(err)
	}
	p, ok := cpuPercent(a, b)
	if !ok || p != 50 {
		t.Fatalf("got %v %v", p, ok)
	}
	if _, ok := cpuPercent(b, a); ok {
		t.Fatal("accepted counter reset")
	}
	if _, ok := cpuPercent(b, b); ok {
		t.Fatal("accepted zero interval")
	}
}

func TestCPUBoundaries(t *testing.T) {
	tests := []struct {
		name, current string
		want          float64
		valid         bool
	}{
		{"idle", "cpu 100 0 30 110 10 0 0 0\ncpu0 0", 0, true},
		{"busy", "cpu 100 0 30 100 10 1 4 5\ncpu0 0", 100, true},
		{"iowait", "cpu 100 0 30 100 20 0 0 0\ncpu0 0", 0, true},
		{"hotplug", "cpu 110 0 30 100 10 0 0 0\ncpu0 0\ncpu1 0", 0, false},
		{"overflow", "cpu 18446744073709551615 18446744073709551615 30 100 10 0 0 0\ncpu0 0", 0, false},
	}
	a, err := parseCPU("cpu 100 0 30 100 10 0 0 0\ncpu0 0")
	if err != nil {
		t.Fatal(err)
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			b, err := parseCPU(tc.current)
			if err != nil {
				t.Fatal(err)
			}
			got, valid := cpuPercent(a, b)
			if valid != tc.valid || got != tc.want {
				t.Fatalf("got %v %v", got, valid)
			}
		})
	}
}
