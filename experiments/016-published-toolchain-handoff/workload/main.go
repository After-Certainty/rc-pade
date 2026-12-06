package main

import (
	"fmt"
	"os"
)

func init() {
	declaration()
}

// Minimal ordinary workload entrypoint for Experiment 016 Profile generation.
// Runtime behavior is intentionally trivial; demand is declared in conditions.go.
func main() {
	fmt.Fprintln(os.Stdout, "exp016-workload: declaration-only demo")
}
