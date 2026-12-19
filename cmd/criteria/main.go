// Command criteria checks and runs the acceptance criteria of an issue.
//
//	criteria check ISSUE_FILE
//	criteria run ISSUE_FILE BASE_URL
//	criteria feature ISSUE_FILE FEATURE_FILE  prints "scenarios" and writes the feature, or prints "http"
//	criteria wait BASE_URL
package main

import (
	"context"
	"fmt"
	"net/http"
	"os"
	"time"

	"github.com/trungdq2295/software-factory/internal/criteria"
)

func main() {
	if err := run(os.Args[1:]); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}

func run(args []string) error {
	if len(args) < 2 || ((args[0] == "run" || args[0] == "feature") && len(args) < 3) {
		return fmt.Errorf("usage: criteria check ISSUE_FILE | run ISSUE_FILE BASE_URL | feature ISSUE_FILE FEATURE_FILE | wait BASE_URL")
	}
	if args[0] == "wait" {
		return waitReady(&http.Client{Timeout: 10 * time.Second}, args[1], 90*time.Second)
	}
	body, err := os.ReadFile(args[1])
	if err != nil {
		return err
	}
	if args[0] == "feature" {
		feature, ok, err := criteria.Scenarios(string(body))
		if err != nil {
			return err
		}
		if !ok {
			fmt.Println("http")
			return nil
		}
		fmt.Println("scenarios")
		return os.WriteFile(args[2], []byte(feature), 0o644)
	}
	cs, err := criteria.Parse(string(body))
	if err != nil {
		return err
	}

	switch args[0] {
	case "check":
		fmt.Printf("%d acceptance criteria found\n", len(cs))
		return nil
	case "run":
		client := &http.Client{Timeout: 10 * time.Second}
		if err := waitReady(client, args[2], 90*time.Second); err != nil {
			return err
		}
		report, ok := criteria.Report(criteria.Run(context.Background(), client, args[2], cs))
		fmt.Print(report)
		if !ok {
			return fmt.Errorf("acceptance criteria failed")
		}
		return nil
	}
	return fmt.Errorf("unknown command %q", args[0])
}

// The app is started just before the criteria run, so wait until it answers at all.
func waitReady(client *http.Client, url string, limit time.Duration) error {
	deadline := time.Now().Add(limit)
	for {
		resp, err := client.Get(url)
		if err == nil {
			resp.Body.Close()
			return nil
		}
		if time.Now().After(deadline) {
			return fmt.Errorf("app at %s not reachable after %s: %w", url, limit, err)
		}
		time.Sleep(2 * time.Second)
	}
}
