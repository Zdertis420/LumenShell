package main

import (
	"math"
	"path/filepath"
	"strconv"
	"strings"
	"syscall"
)

type mount struct{ ID, Path, Type, Source string }

func parseMounts(raw string) []mount {
	out := []mount{}
	unescape := strings.NewReplacer("\\040", " ", "\\011", "\t", "\\012", "\n", "\\134", "\\")
	for _, line := range strings.Split(raw, "\n") {
		f := strings.Fields(line)
		if len(f) < 10 {
			continue
		}
		for i := 6; i+3 < len(f); i++ {
			if f[i] == "-" {
				out = append(out, mount{ID: f[0], Path: unescape.Replace(f[4]), Type: f[i+1], Source: unescape.Replace(f[i+2])})
				break
			}
		}
	}
	return out
}

func localMount(m mount) bool {
	return contains([]string{"ext2", "ext3", "ext4", "btrfs", "xfs", "f2fs", "jfs", "reiserfs", "zfs", "bcachefs", "vfat", "exfat", "ntfs", "ntfs3", "fuseblk", "iso9660", "udf", "tmpfs", "ramfs", "overlay", "squashfs", "erofs", "nilfs2", "hfs", "hfsplus", "ufs"}, m.Type) &&
		(m.Type != "fuseblk" || strings.HasPrefix(m.Source, "/dev/"))
}

func (c collector) mounts() []mount {
	return parseMounts(readText(filepath.Join(c.proc, "self/mountinfo")))
}

func (c collector) diskSample(r sampleRequest, path string) measurement {
	valid := map[string]bool{}
	for _, m := range c.mounts() {
		if m.Path == path {
			if !localMount(m) {
				return unavailable(r, "mount_not_local")
			}
			valid[m.ID] = true
		}
	}
	if len(valid) == 0 {
		return unavailable(r, "missing_source")
	}
	const oPath = 0x200000
	fd, err := syscall.Open(path, oPath|syscall.O_CLOEXEC|syscall.O_NOFOLLOW, 0)
	if err != nil {
		return unavailable(r, reasonFor(err))
	}
	defer syscall.Close(fd)
	id := ""
	for _, line := range strings.Split(readText(filepath.Join(c.proc, "self/fdinfo", strconv.Itoa(fd))), "\n") {
		f := strings.Fields(line)
		if len(f) == 2 && f[0] == "mnt_id:" {
			id = f[1]
			break
		}
	}
	if !valid[id] {
		return unavailable(r, "mount_changed")
	}
	var stat syscall.Statfs_t
	if err := syscall.Fstatfs(fd, &stat); err != nil {
		return unavailable(r, reasonFor(err))
	}
	still := false
	for _, m := range c.mounts() {
		if m.Path == path && m.ID == id && localMount(m) {
			still = true
		}
	}
	if !still {
		return unavailable(r, "mount_changed")
	}
	bsize := stat.Frsize
	if bsize <= 0 {
		bsize = stat.Bsize
	}
	return diskCapacity(r, path, stat.Bavail, stat.Blocks, bsize)
}

func diskCapacity(r sampleRequest, path string, availableBlocks, totalBlocks uint64, bsize int64) measurement {
	if bsize <= 0 || availableBlocks > math.MaxUint64/uint64(bsize) || totalBlocks > math.MaxUint64/uint64(bsize) {
		return unavailable(r, "invalid_reading")
	}
	return available(r, path, "bytes", float64(availableBlocks*uint64(bsize)), ptr(float64(totalBlocks*uint64(bsize))))
}
