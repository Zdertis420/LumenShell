package main

import (
	"os"
	"path/filepath"
	"testing"
)

func TestStableSensorIdentityAndZero(t *testing.T) {
	root := t.TempDir()
	device := filepath.Join(root, "devices/platform/coretemp.0")
	putFixture(t, device, "hwmon/hwmon2/name", "coretemp\n")
	putFixture(t, device, "hwmon/hwmon2/temp1_label", "Package id 0\n")
	putFixture(t, device, "hwmon/hwmon2/temp1_input", "-1000\n")
	putFixture(t, device, "hwmon/hwmon2/fan1_label", "CPU Fan\n")
	putFixture(t, device, "hwmon/hwmon2/fan1_input", "0\n")
	class := filepath.Join(root, "class/hwmon")
	if err := os.MkdirAll(class, 0755); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(filepath.Join(device, "hwmon/hwmon2"), filepath.Join(class, "hwmon2")); err != nil {
		t.Fatal(err)
	}
	c := collector{sys: root}
	sensors := c.sensors()
	if len(sensors) != 2 {
		t.Fatalf("got %v", sensors)
	}
	for _, s := range sensors {
		m := c.readSensor(sampleRequest{Metric: s.Metrics[0], SourceID: s.ID}, s)
		if m.State != "available" || m.Value == nil {
			t.Fatalf("got %+v", m)
		}
		if s.Unit == "rpm" && *m.Value != 0 {
			t.Fatal("zero fan lost")
		}
		if s.Unit == "celsius" && *m.Value != -1 {
			t.Fatal("negative temperature lost")
		}
		if s.Association != "cpu" || s.Rank >= 100 {
			t.Errorf("known CPU sensor not associated: %+v", s)
		}
	}
	if err := os.Rename(filepath.Join(device, "hwmon/hwmon2"), filepath.Join(device, "hwmon/hwmon7")); err != nil {
		t.Fatal(err)
	}
	if err := os.Remove(filepath.Join(class, "hwmon2")); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(filepath.Join(device, "hwmon/hwmon7"), filepath.Join(class, "hwmon7")); err != nil {
		t.Fatal(err)
	}
	renumbered := c.sensors()
	if len(renumbered) != len(sensors) || renumbered[0].ID != sensors[0].ID || renumbered[1].ID != sensors[1].ID {
		t.Fatalf("unstable IDs %v %v", sensors, renumbered)
	}
	for _, s := range renumbered {
		fault := filepath.Join(filepath.Dir(s.Path), filepath.Base(s.Path[:len(s.Path)-len("_input")])+"_fault")
		if err := os.WriteFile(fault, []byte("1"), 0600); err != nil {
			t.Fatal(err)
		}
		if m := c.readSensor(sampleRequest{Metric: s.Metrics[0], SourceID: s.ID}, s); m.State != "unavailable" || m.Value != nil {
			t.Fatalf("faulty sensor reported value: %+v", m)
		}
		if err := os.Remove(fault); err != nil {
			t.Fatal(err)
		}
		if m := c.readSensor(sampleRequest{Metric: s.Metrics[0], SourceID: s.ID}, s); m.State != "available" {
			t.Fatalf("sensor failed to recover: %+v", m)
		}
		if os.Geteuid() != 0 {
			if err := os.Chmod(s.Path, 0); err != nil {
				t.Fatal(err)
			}
			m := c.readSensor(sampleRequest{Metric: s.Metrics[0], SourceID: s.ID}, s)
			if m.Reason != "permission_denied" || m.Value != nil {
				t.Fatalf("denied reading: %+v", m)
			}
			if err := os.Chmod(s.Path, 0600); err != nil {
				t.Fatal(err)
			}
		}
	}
	putFixture(t, device, "hwmon/hwmon8/name", "coretemp\n")
	putFixture(t, device, "hwmon/hwmon8/temp1_input", "12000\n")
	if err := os.Symlink(filepath.Join(device, "hwmon/hwmon8"), filepath.Join(class, "hwmon8")); err != nil {
		t.Fatal(err)
	}
	for _, s := range c.sensors() {
		if s.Unit == "celsius" {
			m := c.readSensor(sampleRequest{Metric: "cpu-temperature", SourceID: s.ID}, s)
			if m.Reason != "ambiguous_source" || m.Value != nil {
				t.Fatalf("ambiguous source used: %+v", m)
			}
		}
	}
}

func TestCPUTemperatureAndFanRanking(t *testing.T) {
	root := t.TempDir()
	chip := filepath.Join(root, "devices/platform/k10temp/hwmon/hwmon1")
	putFixture(t, chip, "name", "k10temp")
	putFixture(t, chip, "temp1_label", "Tctl")
	putFixture(t, chip, "temp1_input", "40000")
	putFixture(t, chip, "temp2_label", "Tdie")
	putFixture(t, chip, "temp2_input", "35000")
	putFixture(t, chip, "fan1_input", "1000")
	class := filepath.Join(root, "class/hwmon")
	if err := os.MkdirAll(class, 0755); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(chip, filepath.Join(class, "hwmon1")); err != nil {
		t.Fatal(err)
	}
	sources := (collector{sys: root}).sensors()
	ranks := map[string]int{}
	for _, s := range sources {
		if s.Unit == "rpm" && s.Association != "shared" {
			t.Fatal("unlabeled fan assigned to CPU automatically")
		}
		ranks[s.Label] = s.Rank
	}
	if len(sources) != 3 || ranks["k10temp Tdie temp2"] >= ranks["k10temp Tctl temp1"] {
		t.Fatalf("unexpected ranking %+v", sources)
	}
}
