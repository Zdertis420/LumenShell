package tests

import (
	"encoding/json"
	"testing"
)

func TestMonitoringProtocol(t *testing.T) {
	bad := parseEnvelope(t, runProgram("monitoring", `{"protocol":1,"group":"memory","requests":[{"metric":"cpu-load","sourceId":"system:cpu"}]}`, nil, "sample"))
	if bad.OK || bad.Error == nil || bad.Error.Code != "bad_input" {
		t.Fatalf("invalid request accepted: %+v", bad)
	}
	result := parseEnvelope(t, runProgram("monitoring", `{"protocol":1,"group":"memory","requests":[{"metric":"ram","sourceId":"system:ram"},{"metric":"swap","sourceId":"system:swap"}]}`, nil, "sample"))
	if !result.OK {
		t.Fatalf("memory sample failed: %+v", result)
	}
	var data struct {
		Measurements []struct {
			Metric, State, Unit string
			Value               *float64
		}
	}
	if err := json.Unmarshal(result.Data, &data); err != nil {
		t.Fatal(err)
	}
	if len(data.Measurements) != 2 || data.Measurements[0].Metric != "ram" || data.Measurements[1].Metric != "swap" {
		t.Fatalf("unexpected measurements: %+v", data)
	}
	if data.Measurements[0].State != "available" || data.Measurements[0].Value == nil || data.Measurements[0].Unit != "bytes" {
		t.Fatalf("RAM reading unavailable: %+v", data.Measurements[0])
	}
	discovered := parseEnvelope(t, runProgram("monitoring", `{"protocol":1,"domains":["mounts"]}`, nil, "discover"))
	if !discovered.OK {
		t.Fatalf("discovery failed: %+v", discovered)
	}
}
