package main

import (
	"strings"
	"testing"
	"time"
)

func TestNvidiaPartial(t *testing.T) {
	rows := parseNvidia("00000000:01:00.0, GPU-abc, Example GPU, 75, N/A, 120\n")
	if len(rows) != 1 || rows[0].ID != "gpu:pci:0000:01:00.0" || rows[0].Load == nil || *rows[0].Load != 75 || rows[0].Temperature != nil || rows[0].Fan == nil || *rows[0].Fan != 120 {
		t.Fatalf("%+v", rows)
	}
}

func TestNvidiaSelectedColumns(t *testing.T) {
	rows := parseNvidiaFields(strings.NewReader("0000:03:00.0, GPU-abc, Example GPU, 0\n"), []string{"pci.bus_id", "uuid", "name", "fan.speed"})
	if len(rows) != 1 || rows[0].Load != nil || rows[0].Fan == nil || *rows[0].Fan != 0 {
		t.Fatalf("%+v", rows)
	}
}

func TestBoundedCommandReapsOnDeadline(t *testing.T) {
	start := time.Now()
	if _, err := boundedCommand("sleep", []string{"3"}, 100); err == nil {
		t.Fatal("overdue process succeeded")
	}
	if time.Since(start) > time.Second {
		t.Fatal("overdue process was not reaped promptly")
	}
	if _, err := boundedCommand("lumen-monitoring-test-nonexistent", nil, 100); err == nil {
		t.Fatal("missing process succeeded")
	}
}
