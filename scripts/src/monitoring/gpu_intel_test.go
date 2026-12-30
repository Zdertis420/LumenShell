package main

import "testing"

func TestIntelRenderBusy(t *testing.T) {
	p, ok := intelBusy(map[string]any{"engines": map[string]any{"Render/3D/0": map[string]any{"busy": 20.0}, "Render/3D/1": map[string]any{"busy": 40.0}, "Video/0": map[string]any{"busy": 100.0}}})
	if !ok || p != 30 {
		t.Fatalf("%v %v", p, ok)
	}
}

func TestIntelMissingToolAndUnsupportedSamples(t *testing.T) {
	if _, ok := intelBusy(map[string]any{"engines": map[string]any{"Video/0": map[string]any{"busy": 20.0}}}); ok {
		t.Fatal("video engines mislabeled as graphics load")
	}
	if _, ok := intelBusy(map[string]any{"engines": map[string]any{"Render/3D": map[string]any{"busy": 101.0}}}); ok {
		t.Fatal("invalid utilization accepted")
	}
	t.Setenv("PATH", t.TempDir())
	if value := (collector{}).intelSample(source{Path: "/sys/devices/test"}, 100); value != nil {
		t.Fatal("missing tool returned a measurement")
	}
}
