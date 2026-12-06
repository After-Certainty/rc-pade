package main

import (
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

func TestVersionFlagReportsDefaults(t *testing.T) {
	bin := buildTestCLI(t, "", "", "")
	out, err := exec.Command(bin, "--version").CombinedOutput()
	if err != nil {
		t.Fatalf("--version failed: %v\n%s", err, out)
	}
	got := strings.TrimSpace(string(out))
	if got != "dev" {
		t.Fatalf("--version = %q, want %q", got, "dev")
	}
}

func TestVersionFlagReportsReleaseMetadata(t *testing.T) {
	bin := buildTestCLI(t, "v0.1.0", "abc1234", "2026-12-06T20:00:00Z")
	out, err := exec.Command(bin, "--version").CombinedOutput()
	if err != nil {
		t.Fatalf("--version failed: %v\n%s", err, out)
	}
	want := "v0.1.0 (abc1234, built 2026-12-06T20:00:00Z)"
	got := strings.TrimSpace(string(out))
	if got != want {
		t.Fatalf("--version = %q, want %q", got, want)
	}

	out, err = exec.Command(bin, "-version").CombinedOutput()
	if err != nil {
		t.Fatalf("-version failed: %v\n%s", err, out)
	}
	if got := strings.TrimSpace(string(out)); got != want {
		t.Fatalf("-version = %q, want %q", got, want)
	}
}

func TestVersionFlagPreservesUnknownCommandExit(t *testing.T) {
	bin := buildTestCLI(t, "", "", "")
	cmd := exec.Command(bin, "not-a-command")
	out, err := cmd.CombinedOutput()
	if err == nil {
		t.Fatal("expected non-zero exit for unknown command")
	}
	if ee, ok := err.(*exec.ExitError); !ok || ee.ExitCode() != 2 {
		t.Fatalf("exit code = %v, want 2; output:\n%s", err, out)
	}
	if !strings.Contains(string(out), "usage:") {
		t.Fatalf("missing usage output:\n%s", out)
	}
}

func buildTestCLI(t *testing.T, version, commit, buildTime string) string {
	t.Helper()
	bin := filepath.Join(t.TempDir(), "rc-pade")
	ldflags := []string{"-s", "-w"}
	if version != "" {
		ldflags = append(ldflags, "-X", "github.com/After-Certainty/rc-pade/internal/version.Version="+version)
	}
	if commit != "" {
		ldflags = append(ldflags, "-X", "github.com/After-Certainty/rc-pade/internal/version.Commit="+commit)
	}
	if buildTime != "" {
		ldflags = append(ldflags, "-X", "github.com/After-Certainty/rc-pade/internal/version.BuildTime="+buildTime)
	}
	args := []string{"build", "-o", bin, "-ldflags", strings.Join(ldflags, " "), "."}
	cmd := exec.Command("go", args...)
	out, err := cmd.CombinedOutput()
	if err != nil {
		t.Fatalf("go build: %v\n%s", err, out)
	}
	return bin
}
