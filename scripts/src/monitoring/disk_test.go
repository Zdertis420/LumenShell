package main

import (
	"math"
	"testing"
)

func TestMountParsing(t *testing.T) {
	mounts := parseMounts("22 1 8:1 / / rw - ext4 /dev/sda1 rw\n23 22 8:2 / /media/my\\040disk rw - ext4 /dev/sdb1 rw\n24 22 0:42 / /remote rw - nfs server:/x rw\n")
	if len(mounts) != 3 || mounts[1].Path != "/media/my disk" || !localMount(mounts[1]) || localMount(mounts[2]) {
		t.Fatalf("%+v", mounts)
	}
}

func TestDiskCapacityArithmetic(t *testing.T) {
	r := sampleRequest{Metric: "disk", SourceID: "mount:/"}
	m := diskCapacity(r, "/", 20, 100, 4096)
	if m.State != "available" || m.Value == nil || *m.Value != 81920 || m.Total == nil || *m.Total != 409600 {
		t.Fatalf("%+v", m)
	}
	m = diskCapacity(r, "/", 0, 100, 4096)
	if m.Value == nil || *m.Value != 0 {
		t.Fatalf("full disk: %+v", m)
	}
	m = diskCapacity(r, "/", math.MaxUint64, math.MaxUint64, 4096)
	if m.State != "unavailable" {
		t.Fatalf("overflow: %+v", m)
	}
}

func TestDiskMissingAndRemoteMount(t *testing.T) {
	proc := t.TempDir()
	putFixture(t, proc, "self/mountinfo", "22 1 8:1 / / rw - ext4 /dev/sda1 rw\n24 22 0:42 / /remote rw - nfs server:/x rw\n")
	c := collector{proc: proc}
	r := sampleRequest{Metric: "disk", SourceID: "mount:/removed"}
	if m := c.diskSample(r, "/removed"); m.Reason != "missing_source" || m.Value != nil {
		t.Fatalf("parent substituted: %+v", m)
	}
	r.SourceID = "mount:/remote"
	if m := c.diskSample(r, "/remote"); m.Reason != "mount_not_local" || m.Value != nil {
		t.Fatalf("remote path was probed: %+v", m)
	}
}
