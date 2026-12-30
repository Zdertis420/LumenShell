package main

import (
	"encoding/json"
	"testing"
)

func TestRequestValidation(t *testing.T) {
	for _, raw := range []string{
		`{"protocol":2,"group":"cpu","requests":[{"metric":"cpu-load","sourceId":"system:cpu"}]}`,
		`{"protocol":1,"group":"memory","requests":[{"metric":"cpu-load","sourceId":"system:cpu"}]}`,
		`{"protocol":1,"group":"sensor:/etc/passwd","requests":[{"metric":"cpu-fan","sourceId":"/etc/passwd"}]}`,
	} {
		var req request
		if err := json.Unmarshal([]byte(raw), &req); err != nil {
			t.Fatal(err)
		}
		if err := validateSample(req); err == nil {
			t.Errorf("accepted invalid request %s", raw)
		}
	}
}

func TestUnavailableDoesNotContainZero(t *testing.T) {
	m := unavailable(sampleRequest{Metric: "ram", SourceID: "system:ram"}, "missing_source")
	if m.Value != nil || m.State != "unavailable" {
		t.Fatalf("unexpected result %+v", m)
	}
}

func TestInvalidMeasurementValues(t *testing.T) {
	r := sampleRequest{Metric: "cpu-load", SourceID: "system:cpu"}
	for _, value := range []float64{-1, 101} {
		if got := available(r, "CPU", "percent", value, nil); got.State != "unavailable" || got.Value != nil {
			t.Fatalf("%+v", got)
		}
	}
}
