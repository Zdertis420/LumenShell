package tests

import (
	"encoding/json"
	"os"
	"path/filepath"
	"reflect"
	"strings"
	"testing"
)

func TestNotificationSettingsFallBackPerKey(t *testing.T) {
	manifest, err := os.ReadFile(filepath.Join(repoRoot, "modules", "notifications", "module.json"))
	if err != nil {
		t.Fatal(err)
	}
	var module map[string]any
	if err := json.Unmarshal(manifest, &module); err != nil {
		t.Fatal(err)
	}
	definition := map[string]any{"id": "notifications", "defaultEnabled": true, "settings": module["settings"]}
	user := writeFile(t, `{"modules":{"notifications":{"anchor":"middle","width":10,"textRole":"unknown","bodyFontWeight":"invalid","defaultTimeoutMs":0,"timerStyle":"invalid","timerThickness":0,"timerRole":"unknown","offsetX":-12,"maxVisible":5,"titleFontItalic":true,"borderRole":"primary","timerSize":24}}}`)
	resolved := resolveWithModules(t, user, definition)
	settings := modulesOf(resolved.Values, "notifications")
	wantErrors := map[string]bool{
		"modules.notifications.anchor":           true,
		"modules.notifications.width":            true,
		"modules.notifications.textRole":         true,
		"modules.notifications.bodyFontWeight":   true,
		"modules.notifications.defaultTimeoutMs": true,
		"modules.notifications.timerStyle":       true,
		"modules.notifications.timerThickness":   true,
		"modules.notifications.timerRole":        true,
	}
	for _, problem := range resolved.Errors {
		if !wantErrors[problem.Key] {
			t.Errorf("unexpected settings error: %+v", problem)
		}
		delete(wantErrors, problem.Key)
	}
	if len(wantErrors) != 0 {
		t.Errorf("missing settings errors: %v", wantErrors)
	}
	for key, want := range map[string]any{
		"anchor": "top-right", "width": float64(360), "textRole": "onSurface",
		"bodyFontWeight": nil, "defaultTimeoutMs": float64(5000),
		"offsetX": float64(-12), "maxVisible": float64(5),
		"titleFontItalic": true, "borderRole": "primary",
		"timerStyle": "none", "timerThickness": nil, "timerRole": "primary", "timerSize": float64(24),
	} {
		if got := settings[key]; !reflect.DeepEqual(got, want) {
			t.Errorf("%s: got %#v, want %#v", key, got, want)
		}
	}
	for _, style := range []string{"none", "text", "line", "circle"} {
		user := writeFile(t, `{"modules":{"notifications":{"timerStyle":"`+style+`"}}}`)
		resolved := resolveWithModules(t, user, definition)
		if got := modulesOf(resolved.Values, "notifications")["timerStyle"]; got != style || len(resolved.Errors) != 0 {
			t.Errorf("timerStyle %q: resolved to %v, errors: %v", style, got, resolved.Errors)
		}
	}
}

func TestNotificationCenterSettings(t *testing.T) {
	manifest, err := os.ReadFile(filepath.Join(repoRoot, "modules", "notifications", "module.json"))
	if err != nil {
		t.Fatal(err)
	}
	var module map[string]any
	if err := json.Unmarshal(manifest, &module); err != nil {
		t.Fatal(err)
	}
	rules := module["settings"].(map[string]any)
	if len(rules) != 121 || module["api"] != "1.4" {
		t.Errorf("expected API 1.4 and 121 settings, got %v and %d", module["api"], len(rules))
	}
	expected := map[string]any{
		"historyLimit": float64(100), "doNotDisturb": false, "allowCriticalDuringDnd": true,
		"centerAnchor": "auto", "centerScreen": "", "centerOffsetX": float64(0), "centerOffsetY": float64(0),
		"centerWidth": float64(420), "centerHeight": float64(520), "centerCloseOnOutside": true,
		"centerBodyPreviewLines": float64(3), "centerSurfaceRole": "surface", "centerTextRole": "onSurface",
		"centerMutedRole": "onSurfaceVariant", "centerRowRole": "surfaceVariant", "centerUnreadRole": "primary",
		"centerCriticalRole": "error", "centerBorderRole": "outline", "centerActionRole": "primary", "centerActionTextRole": "onPrimary",
		"centerSurfaceOpacity": float64(1), "centerRowOpacity": float64(1), "bellDndRole": "tertiary", "bellUnavailableRole": "outline",
		"bellBackgroundOpacity": float64(1), "bellBadgeRole": "primary", "bellBadgeTextRole": "onPrimary",
	}
	for _, key := range strings.Fields("centerMargin centerPadding centerGap centerRowGap centerRadius centerRowRadius centerBorderWidth centerRowPadding bellSize bellStrokeWidth bellPadding bellRadius bellGap bellRole bellBackgroundRole bellBadgeRadius bellBadgePadding bellIcon bellDndIcon bellUnavailableIcon bellIconFontFamily") {
		expected[key] = nil
	}
	for _, role := range strings.Fields("centerHeading centerSource centerTitle centerBody centerTimestamp centerControl bellBadge") {
		for _, suffix := range []string{"FontFamily", "FontSize", "FontWeight", "FontItalic"} {
			expected[role+suffix] = nil
		}
	}
	if len(expected) != 76 {
		t.Fatalf("test matrix has %d additions", len(expected))
	}
	definition := map[string]any{"id": "notifications", "defaultEnabled": true, "settings": rules}
	for key, want := range expected {
		rule, ok := rules[key].(map[string]any)
		if !ok || !reflect.DeepEqual(rule["default"], want) {
			t.Errorf("%s: expected default %#v, got %v", key, want, rule)
		}
	}
	for key, bounds := range map[string][2]float64{
		"historyLimit": {1, 500}, "centerOffsetX": {-4096, 4096}, "centerOffsetY": {-4096, 4096},
		"centerWidth": {120, 2048}, "centerHeight": {120, 2048}, "centerMargin": {0, 256},
		"centerPadding": {0, 128}, "centerGap": {0, 128}, "centerRowGap": {0, 128}, "centerRadius": {0, 128}, "centerRowRadius": {0, 128},
		"centerBorderWidth": {0, 16}, "centerRowPadding": {0, 128}, "centerBodyPreviewLines": {1, 20},
		"centerSurfaceOpacity": {0, 1}, "centerRowOpacity": {0, 1}, "bellBackgroundOpacity": {0, 1},
		"bellSize": {8, 128}, "bellStrokeWidth": {1, 16}, "bellPadding": {0, 64}, "bellRadius": {0, 64},
		"bellGap": {0, 64}, "bellBadgeRadius": {0, 64}, "bellBadgePadding": {0, 64},
	} {
		rule, _ := rules[key].(map[string]any)
		if rule["min"] != bounds[0] || rule["max"] != bounds[1] {
			t.Errorf("%s: expected range %v, got %v", key, bounds, rule)
		}
	}
	for key := range expected {
		rule, _ := rules[key].(map[string]any)
		if strings.HasSuffix(key, "Role") {
			if !reflect.DeepEqual(rule["enum"], rules["textRole"].(map[string]any)["enum"]) {
				t.Errorf("%s: incorrect theme role enum", key)
			}
		}
		if strings.HasSuffix(key, "FontWeight") && !reflect.DeepEqual(rule["enum"], rules["titleFontWeight"].(map[string]any)["enum"]) {
			t.Errorf("%s: incorrect font weight enum", key)
		}
		if strings.HasSuffix(key, "FontSize") && (rule["min"] != float64(1) || rule["max"] != float64(96)) {
			t.Errorf("%s: incorrect font size range", key)
		}
	}
	user := writeFile(t, `{"modules":{"notifications":{"historyLimit":501,"centerAnchor":"middle","centerOffsetX":4097,"centerOffsetY":-4096,"centerWidth":119,"centerBodyFontSize":97,"centerBodyFontItalic":true,"bellRole":"wrong","bellIcon":"abcdefghijklmnopq","doNotDisturb":true}}}`)
	resolved := resolveWithModules(t, user, definition)
	settings := modulesOf(resolved.Values, "notifications")
	for key, want := range map[string]any{"historyLimit": float64(100), "centerAnchor": "auto", "centerOffsetX": float64(0), "centerOffsetY": float64(-4096), "centerWidth": float64(420), "centerBodyFontSize": nil, "centerBodyFontItalic": true, "bellRole": nil, "bellIcon": nil, "doNotDisturb": true} {
		if !reflect.DeepEqual(settings[key], want) {
			t.Errorf("%s: got %#v want %#v", key, settings[key], want)
		}
	}
	if len(resolved.Errors) != 7 {
		t.Errorf("expected seven bad overrides, got %v", resolved.Errors)
	}
	for _, anchor := range strings.Fields("auto top-left top-center top-right left-center right-center bottom-left bottom-center bottom-right") {
		user := writeFile(t, `{"modules":{"notifications":{"centerAnchor":"`+anchor+`","historyLimit":1,"centerOffsetX":4096,"centerOffsetY":-4096}}}`)
		resolved := resolveWithModules(t, user, definition)
		if got := modulesOf(resolved.Values, "notifications")["centerAnchor"]; got != anchor || len(resolved.Errors) != 0 {
			t.Errorf("valid anchor %q: got %v, errors %v", anchor, got, resolved.Errors)
		}
	}
	config := writeFile(t, `{"modules":{"notifications":{"maxVisible":5}}}`)
	defs := []map[string]any{definition}
	if result := setModuleKeys(t, config, defs, change("modules.notifications.doNotDisturb", true)); !result.OK {
		t.Errorf("DND override failed: %+v", result.Error)
	}
	if got := modulesOf(readTree(t, config), "notifications"); len(got) != 2 || got["doNotDisturb"] != true || got["maxVisible"] != float64(5) {
		t.Errorf("expected only explicit overrides, got %v", got)
	}
	if result := unsetModuleKeys(t, config, defs, "modules.notifications.doNotDisturb"); !result.OK {
		t.Errorf("DND reset failed: %+v", result.Error)
	}
	if got := modulesOf(readTree(t, config), "notifications"); len(got) != 1 || got["maxVisible"] != float64(5) {
		t.Errorf("reset changed unrelated overrides: %v", got)
	}
	if result := setModuleKeys(t, config, defs, change("modules.notifications.doNotDisturb", "yes")); result.OK {
		t.Error("invalid DND override was accepted")
	}
	if got := modulesOf(readTree(t, config), "notifications"); len(got) != 1 || got["maxVisible"] != float64(5) {
		t.Errorf("failed write changed resolved overrides: %v", got)
	}
}
