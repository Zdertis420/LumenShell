package main

import (
	"bytes"
	"context"
	"encoding/csv"
	"io"
	"os/exec"
	"strconv"
	"strings"
	"syscall"
	"time"
)

type nvidiaReading struct {
	ID, Name               string
	Load, Temperature, Fan *float64
}

func parseNumber(v string) *float64 {
	n, err := strconv.ParseFloat(strings.TrimSpace(v), 64)
	if err != nil {
		return nil
	}
	return ptr(n)
}

func normalizedPCI(s string) string {
	s = strings.ToLower(strings.TrimSpace(s))
	if len(s) > 12 {
		s = s[len(s)-12:]
	}
	if !pciID.MatchString(s) {
		return ""
	}
	return "gpu:pci:" + s
}

func parseNvidia(text string) []nvidiaReading {
	return parseNvidiaFields(strings.NewReader(text), []string{"pci.bus_id", "uuid", "name", "utilization.gpu", "temperature.gpu", "fan.speed"})
}

func parseNvidiaFields(input io.Reader, columns []string) []nvidiaReading {
	reader := csv.NewReader(input)
	reader.TrimLeadingSpace = true
	reader.FieldsPerRecord = len(columns)
	out := []nvidiaReading{}
	for {
		row, err := reader.Read()
		if err != nil {
			break
		}
		r := nvidiaReading{ID: normalizedPCI(row[0]), Name: strings.TrimSpace(row[2])}
		if r.ID == "" && strings.HasPrefix(strings.TrimSpace(row[1]), "GPU-") {
			r.ID = "gpu:nvidia:" + strings.TrimSpace(row[1])
		}
		for i, col := range columns {
			switch col {
			case "utilization.gpu":
				r.Load = parseNumber(row[i])
			case "temperature.gpu":
				r.Temperature = parseNumber(row[i])
			case "fan.speed":
				r.Fan = parseNumber(row[i])
			}
		}
		if r.ID != "" {
			out = append(out, r)
		}
	}
	return out
}

func childBudget(ms int) time.Duration {
	if ms < 1 || ms > 60000 {
		ms = 1000
	}
	return time.Duration(ms*8/10) * time.Millisecond
}

func boundedCommand(name string, args []string, budget int) ([]byte, error) {
	ctx, cancel := context.WithTimeout(context.Background(), childBudget(budget))
	defer cancel()
	cmd := exec.CommandContext(ctx, name, args...)
	cmd.SysProcAttr = &syscall.SysProcAttr{Pdeathsig: syscall.SIGKILL}
	cmd.Env = append(cmd.Environ(), "LC_ALL=C")
	pipe, err := cmd.StdoutPipe()
	if err != nil {
		return nil, err
	}
	if err = cmd.Start(); err != nil {
		return nil, err
	}
	out, err := io.ReadAll(io.LimitReader(pipe, (1<<20)+1))
	if len(out) > 1<<20 || err != nil {
		cancel()
		_ = cmd.Wait()
		return nil, io.ErrShortBuffer
	}
	if err = cmd.Wait(); err != nil {
		return nil, err
	}
	return out, nil
}

func (c collector) nvidiaSample(g source, req request) []nvidiaReading {
	columns := []string{"pci.bus_id", "uuid", "name"}
	for _, item := range req.Requests {
		var column string
		switch item.Metric {
		case "gpu-load":
			column = "utilization.gpu"
		case "gpu-temperature":
			column = "temperature.gpu"
		case "gpu-fan":
			column = "fan.speed"
		}
		if column != "" && !contains(columns, column) {
			columns = append(columns, column)
		}
	}
	target := strings.TrimPrefix(strings.TrimPrefix(g.ID, "gpu:pci:"), "gpu:nvidia:")
	out, err := boundedCommand("nvidia-smi", []string{"--id=" + target, "--query-gpu=" + strings.Join(columns, ","), "--format=csv,noheader,nounits"}, req.BudgetMs)
	if err != nil {
		return nil
	}
	return parseNvidiaFields(bytes.NewReader(out), columns)
}
