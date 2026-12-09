package launcher

import (
	"os"
	"strings"
	"testing"
)

func TestBuildNiriPlanExportsQsPidAndQuits(t *testing.T) {
	plan, err := buildNiriPlan("", "/usr/bin/dms-greeter qs -p /tmp/shell")
	if err != nil {
		if strings.Contains(err.Error(), "was not found in PATH") {
			t.Skip("niri binary not installed in test environment")
		}
		t.Fatalf("buildNiriPlan failed: %v", err)
	}
	if len(plan.argv) != 3 || plan.argv[0] != "niri" || plan.argv[1] != "-c" {
		t.Fatalf("unexpected argv: %v", plan.argv)
	}
	defer os.Remove(plan.argv[2])

	data, err := os.ReadFile(plan.argv[2])
	if err != nil {
		t.Fatalf("reading generated config: %v", err)
	}
	content := string(data)
	want := `spawn-at-startup "sh" "-c" "sh -c 'DMS_GREETER_QS_PID=$$ exec \"$@\"' _ /usr/bin/dms-greeter qs -p /tmp/shell; niri msg action quit --skip-confirmation"`
	if !strings.Contains(content, want) {
		t.Fatalf("generated niri config missing expected spawn-at-startup line.\ngot:\n%s\nwant substring:\n%s", content, want)
	}
}
