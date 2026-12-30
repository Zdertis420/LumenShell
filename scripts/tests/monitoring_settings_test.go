package tests

import (
	"bytes"
	"encoding/json"
	"os"
	"path/filepath"
	"reflect"
	"strings"
	"testing"
)

var monitorIDs = []string{"bar-cpu-load", "bar-cpu-temperature", "bar-cpu-fan", "bar-gpu-load", "bar-gpu-temperature", "bar-gpu-fan", "bar-ram", "bar-swap", "bar-disk"}

func TestMonitoringManifestsAndSharedPresentation(t *testing.T) {
	mods := scanBundled(t)
	wantSettings := strings.Fields("refreshInterval label precision showSource unavailableBehavior unavailableLabel pendingLabel fontFamily fontSize fontWeight fontItalic textRole backgroundRole backgroundOpacity padding crossPadding margin gap radius borderWidth borderRole borderOpacity minimumLength maximumLength alignment showIcon icon iconFontFamily iconSize iconRole")
	for _, id := range monitorIDs {
		m, ok := mods[id]
		if !ok || !m.Valid || !m.DefaultEnabled || m.Manifest["api"] != "1.5" || len(m.Contributions) != 1 || len(m.Commands) != 0 {
			t.Errorf("%s invalid monitoring module: %+v", id, m)
			continue
		}
		if !reflect.DeepEqual(m.Manifest["permissions"], []any{"contribute:bar", "monitoring.read"}) {
			t.Errorf("%s: wrong permissions", id)
		}
		settings := manifestSettings(t, m)
		for _, key := range wantSettings {
			if _, ok := settings[key]; !ok {
				t.Errorf("%s missing %s", id, key)
			}
		}
		if settings["refreshInterval"]["default"] != float64(2) {
			t.Errorf("%s: wrong interval", id)
		}
		for key, expected := range map[string]any{
			"showSource": false, "unavailableBehavior": "show", "unavailableLabel": "N/A", "pendingLabel": "…",
			"fontFamily": nil, "fontSize": nil, "fontWeight": nil, "fontItalic": nil, "textRole": nil,
			"backgroundRole": nil, "backgroundOpacity": nil, "padding": nil, "crossPadding": float64(0),
			"margin": float64(0), "gap": nil, "radius": nil, "borderWidth": float64(0), "borderRole": "outline",
			"borderOpacity": float64(1), "minimumLength": nil, "maximumLength": nil, "alignment": "center", "showIcon": false,
			"icon": "", "iconFontFamily": nil, "iconSize": nil, "iconRole": nil,
		} {
			if !reflect.DeepEqual(settings[key]["default"], expected) {
				t.Errorf("%s %s default: got %v want %v", id, key, settings[key]["default"], expected)
			}
		}
		for key, bounds := range map[string][2]float64{
			"refreshInterval": {1, 60}, "precision": {0, 3}, "fontSize": {1, 96}, "padding": {0, 64}, "crossPadding": {0, 64},
			"margin": {0, 64}, "gap": {0, 64}, "radius": {0, 64}, "borderWidth": {0, 16}, "backgroundOpacity": {0, 1},
			"borderOpacity": {0, 1}, "minimumLength": {0, 512}, "maximumLength": {1, 1024}, "iconSize": {1, 96},
		} {
			if settings[key]["min"] != bounds[0] || settings[key]["max"] != bounds[1] {
				t.Errorf("%s %s range: %v", id, key, settings[key])
			}
		}
		if strings.HasPrefix(id, "bar-gpu-") && settings["device"]["default"] != "auto" {
			t.Errorf("%s device default", id)
		}
		if (strings.HasSuffix(id, "-temperature") || strings.HasSuffix(id, "-fan")) && settings["sensor"]["default"] != "auto" {
			t.Errorf("%s sensor default", id)
		}
		if strings.HasSuffix(id, "-temperature") && settings["temperatureUnit"]["default"] != "celsius" {
			t.Errorf("%s unit default", id)
		}
		if id == "bar-disk" && settings["mount"]["default"] != "/" {
			t.Error("wrong root mount")
		}
		if id == "bar-swap" && settings["disabledLabel"]["default"] != "Off" {
			t.Error("wrong swap disabled label")
		}
		for _, list := range []string{"left", "center", "right"} {
			for _, name := range manifestSettings(t, mods["bar"])[list]["default"].([]any) {
				if name == id {
					t.Errorf("%s unexpectedly in default bar list", id)
				}
			}
		}
		for _, file := range []string{"Item.qml", "ItemLook.qml"} {
			baseline, err := os.ReadFile(filepath.Join(repoRoot, "modules", monitorIDs[0], file))
			if err != nil {
				t.Fatal(err)
			}
			current, err := os.ReadFile(filepath.Join(repoRoot, "modules", id, file))
			if err != nil || !bytes.Equal(baseline, current) {
				t.Errorf("%s/%s differs from common display", id, file)
			}
		}
	}
}

func TestMonitoringOverridesAndVersion(t *testing.T) {
	raw, err := os.ReadFile(filepath.Join(repoRoot, "modules", "bar-disk", "module.json"))
	if err != nil {
		t.Fatal(err)
	}
	var m map[string]any
	if err := json.Unmarshal(raw, &m); err != nil {
		t.Fatal(err)
	}
	definition := map[string]any{"id": "bar-disk", "defaultEnabled": true, "settings": m["settings"]}
	user := writeFile(t, `{"modules":{"bar-disk":{"refreshInterval":0,"precision":7,"fontSize":18,"mount":"/test","capacityFormat":"percent"}},"unknown":true}`)
	resolved := resolveWithModules(t, user, definition)
	settings := modulesOf(resolved.Values, "bar-disk")
	for key, value := range map[string]any{"refreshInterval": float64(2), "precision": float64(1), "fontSize": float64(18), "mount": "/test", "capacityFormat": "percent"} {
		if !reflect.DeepEqual(settings[key], value) {
			t.Errorf("%s: got %v want %v", key, settings[key], value)
		}
	}
	if len(resolved.Errors) != 2 {
		t.Errorf("expected two invalid setting errors: %+v", resolved.Errors)
	}
	fixtures := stage(t, "monitoring-allowed", "monitoring-denied")
	current := byID(scanWithAPI(t, "", fixtures, "1.5"))
	if !current["monitoring-allowed"].Valid || !current["monitoring-denied"].Valid {
		t.Fatal("1.5 fixtures failed validation")
	}
	old := byID(scanWithAPI(t, "", fixtures, "1.4"))
	if old["monitoring-allowed"].Valid {
		t.Fatal("1.4 accepted monitoring 1.5 module")
	}
}
