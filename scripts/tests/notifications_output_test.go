package tests

import (
	"encoding/json"
	"os"
	"path/filepath"
	"testing"
)

func TestFocusedOutputHelper(t *testing.T) {
	for _, tc := range []struct{ name, response, want string }{
		{"focused", `{"name":"DP-2","make":"Fixture"}`, "DP-2"},
		{"none", `null`, ""},
		{"malformed", `invalid`, ""},
		{"missing", `{"model":"Fixture"}`, ""},
	} {
		t.Run(tc.name, func(t *testing.T) {
			dir := t.TempDir()
			program := filepath.Join(dir, "niri")
			if err := os.WriteFile(program, []byte("#!/bin/sh\n[ \"$*\" = 'msg --json focused-output' ] || exit 1\nprintf '%s\\n' '"+tc.response+"'\n"), 0o755); err != nil {
				t.Fatal(err)
			}
			result := runProgram("modules", `{}`, []string{"PATH=" + dir + ":" + os.Getenv("PATH")}, "focused-output")
			response := parseEnvelope(t, result)
			var data map[string]string
			if err := json.Unmarshal(response.Data, &data); err != nil || !response.OK || len(data) != 1 || data["name"] != tc.want {
				t.Fatalf("focused-output response %s (error %v), want name %q", result.stdout, err, tc.want)
			}
		})
	}
}
