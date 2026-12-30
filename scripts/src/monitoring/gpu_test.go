package main

import (
	"os"
	"path/filepath"
	"testing"
)

func TestGPUDiscoveryUsesStablePCIIdentity(t *testing.T) {
	sys := t.TempDir()
	class := filepath.Join(sys, "class/drm")
	if err := os.MkdirAll(class, 0755); err != nil {
		t.Fatal(err)
	}
	for _, entry := range []struct{ card, address string }{
		{"card7", "0000:03:00.0"}, {"card2", "0000:01:00.0"},
	} {
		path := filepath.Join(sys, "devices", entry.address)
		putFixture(t, path, "class", "0x030000")
		putFixture(t, path, "vendor", "0x1002")
		putFixture(t, path, "gpu_busy_percent", "0")
		if err := os.MkdirAll(filepath.Join(class, entry.card), 0755); err != nil {
			t.Fatal(err)
		}
		if err := os.Symlink(path, filepath.Join(class, entry.card, "device")); err != nil {
			t.Fatal(err)
		}
	}
	c := collector{sys: sys}
	gpus := c.gpus()
	if len(gpus) != 2 || gpus[0].ID != "gpu:pci:0000:01:00.0" {
		t.Fatalf("unexpected GPU catalog %+v", gpus)
	}
	catalog := c.discover([]string{"gpus"})
	if catalog["defaultGpuId"] != gpus[0].ID {
		t.Fatalf("incorrect default GPU: %v", catalog)
	}
	m := c.gpuSample(sampleRequest{Metric: "gpu-load", SourceID: gpus[0].ID}, gpus[0], gpus[0].Group, nil, nil)
	if m.State != "available" || m.Value == nil || *m.Value != 0 {
		t.Fatalf("zero utilization unavailable: %+v", m)
	}
}
