package model

import (
	"strings"
	"testing"
)

func TestParseAddress(t *testing.T) {
	lower := "0x" + strings.Repeat("ab", 20)

	tests := []struct {
		name  string
		input string
		want  string
		ok    bool
	}{
		{"lowercase", lower, lower, true},
		{"mixed case is lowercased", "0x" + strings.Repeat("Ab", 20), lower, true},
		{"empty", "", "", false},
		{"too short", lower[:41], "", false},
		{"too long", lower + "a", "", false},
		{"no prefix", strings.Repeat("a", 42), "", false},
		{"uppercase prefix", "0X" + lower[2:], "", false},
		{"not hex", "0x" + strings.Repeat("g", 40), "", false},
		{"multibyte character", "0x" + strings.Repeat("a", 38) + "é", "", false},
	}

	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			got, ok := ParseAddress(test.input)
			if got != test.want || ok != test.ok {
				t.Errorf("ParseAddress(%q) = %q, %v; want %q, %v", test.input, got, ok, test.want, test.ok)
			}
		})
	}
}
