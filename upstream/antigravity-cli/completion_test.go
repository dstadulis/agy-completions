// SPDX-License-Identifier: MIT

package completion_test

import (
	"bytes"
	"strings"
	"testing"

	completion "agycompletions/upstream/antigravity-cli"
)

func TestRunValidShells(t *testing.T) {
	cases := []struct {
		shell      string
		mustHave   []string
	}{
		{
			shell:    "zsh",
			mustHave: []string{"#compdef agy antigravity", "_agy()", "--dangerously-skip-permissions", "remote-control"},
		},
		{
			shell:    "bash",
			mustHave: []string{"complete -F _agy agy antigravity", "--dangerously-skip-permissions", "remote-control"},
		},
		{
			shell:    "fish",
			mustHave: []string{"complete -c $cmd", "dangerously-skip-permissions", "remote-control"},
		},
	}

	for _, tc := range cases {
		t.Run(tc.shell, func(t *testing.T) {
			var out, errBuf bytes.Buffer
			if err := completion.Run([]string{tc.shell}, &out, &errBuf); err != nil {
				t.Fatalf("Run(%q) unexpected error: %v (stderr=%q)", tc.shell, err, errBuf.String())
			}
			if errBuf.Len() != 0 {
				t.Fatalf("Run(%q) wrote unexpected stderr: %q", tc.shell, errBuf.String())
			}
			got := out.String()
			for _, needle := range tc.mustHave {
				if !strings.Contains(got, needle) {
					t.Errorf("Run(%q) output missing %q", tc.shell, needle)
				}
			}
		})
	}
}

func TestRunHelpFlags(t *testing.T) {
	for _, args := range [][]string{{"-h"}, {"--help"}, {"zsh", "--help"}, {"bash", "-h"}} {
		var out, errBuf bytes.Buffer
		if err := completion.Run(args, &out, &errBuf); err != nil {
			t.Fatalf("Run(%v) unexpected error: %v", args, err)
		}
		if out.Len() != 0 {
			t.Fatalf("Run(%v) expected empty stdout, got %d bytes", args, out.Len())
		}
		if !strings.Contains(errBuf.String(), "Usage: antigravity completion") {
			t.Fatalf("Run(%v) missing usage text in stderr: %q", args, errBuf.String())
		}
	}
}

func TestRunErrors(t *testing.T) {
	cases := []struct {
		name    string
		args    []string
		wantErr string
	}{
		{name: "missing shell", args: nil, wantErr: "missing shell argument"},
		{name: "unknown shell", args: []string{"powershell"}, wantErr: "unsupported shell"},
		{name: "extra positional arg", args: []string{"zsh", "extra"}, wantErr: "unexpected argument"},
		{name: "unknown flag", args: []string{"--bogus"}, wantErr: "flag provided but not defined"},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			var out, errBuf bytes.Buffer
			err := completion.Run(tc.args, &out, &errBuf)
			if err == nil {
				t.Fatalf("Run(%v) expected error containing %q, got nil", tc.args, tc.wantErr)
			}
			if !strings.Contains(err.Error(), tc.wantErr) {
				t.Fatalf("Run(%v) error = %q, want substring %q", tc.args, err.Error(), tc.wantErr)
			}
			if !strings.Contains(errBuf.String(), "Usage: antigravity completion") {
				t.Fatalf("Run(%v) expected usage on stderr, got %q", tc.args, errBuf.String())
			}
		})
	}
}
