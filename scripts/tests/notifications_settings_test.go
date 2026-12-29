package tests

import (
	"encoding/json"
	"os"
	"path/filepath"
	"reflect"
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
