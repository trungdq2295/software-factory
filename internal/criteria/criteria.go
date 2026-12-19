package criteria

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"os/exec"
	"regexp"
	"strconv"
	"strings"
)

var (
	ErrNoSection   = errors.New("no Acceptance criteria section")
	ErrEmpty       = errors.New("Acceptance criteria section has no lines")
	ErrInvalidLine = errors.New("invalid criterion")
	ErrUnsupported = errors.New("UI criteria are not supported yet")
)

var (
	heading   = regexp.MustCompile(`^#{1,6}\s`)
	section   = regexp.MustCompile(`(?i)^#{1,6}\s+acceptance criteria\s*$`)
	request   = regexp.MustCompile(`^(GET|POST|PUT|PATCH|DELETE) (/\S*)(?: (.+))?$`)
	expectRes = regexp.MustCompile(`^(\d{3})(?:, (.+))?$`)
	scenario  = regexp.MustCompile(`^Scenario( Outline)?:`)
)

type Criterion struct {
	Line   string
	Method string
	Path   string
	Body   string
	Status int
	JQ     string
}

type Result struct {
	Criterion Criterion
	Pass      bool
	Detail    string
}

func Parse(issue string) ([]Criterion, error) {
	raw, err := sectionLines(issue)
	if err != nil {
		return nil, err
	}
	lines := make([]string, len(raw))
	for i, l := range raw {
		lines[i] = strings.TrimSpace(l)
	}

	cs := make([]Criterion, 0, len(lines))
	for _, l := range lines {
		c, err := parseLine(l)
		if err != nil {
			return nil, err
		}
		cs = append(cs, c)
	}
	return cs, nil
}

// Scenarios returns the Acceptance criteria section as a Gherkin feature when it is
// written as Given/When/Then scenarios instead of HTTP lines.
func Scenarios(issue string) (string, bool, error) {
	raw, err := sectionLines(issue)
	if err != nil {
		return "", false, err
	}
	n := 0
	for _, l := range raw {
		if scenario.MatchString(strings.TrimSpace(l)) {
			n++
		}
	}
	if n == 0 {
		return "", false, nil
	}
	return "Feature: Acceptance criteria\n\n" + strings.Join(raw, "\n") + "\n", true, nil
}

// sectionLines returns the non-blank lines of the Acceptance criteria section as written.
func sectionLines(issue string) ([]string, error) {
	var lines []string
	found := false
	for _, l := range strings.Split(strings.ReplaceAll(issue, "\r\n", "\n"), "\n") {
		t := strings.TrimSpace(l)
		if !found {
			found = section.MatchString(t)
			continue
		}
		if heading.MatchString(t) {
			break
		}
		if t != "" {
			lines = append(lines, strings.TrimRight(l, " \t"))
		}
	}
	if !found {
		return nil, ErrNoSection
	}
	if len(lines) == 0 {
		return nil, ErrEmpty
	}
	return lines, nil
}

func parseLine(l string) (Criterion, error) {
	item, ok := strings.CutPrefix(l, "- ")
	if !ok {
		item, ok = strings.CutPrefix(l, "* ")
	}
	if !ok {
		return Criterion{}, fmt.Errorf("%w: %q is not a list item", ErrInvalidLine, l)
	}
	item = strings.TrimSpace(item)
	if strings.HasPrefix(item, "UI:") {
		return Criterion{}, fmt.Errorf("%w: %q", ErrUnsupported, item)
	}

	i := strings.LastIndex(item, " -> ")
	if i < 0 {
		return Criterion{}, fmt.Errorf("%w: %q has no \" -> \"", ErrInvalidLine, item)
	}
	req := request.FindStringSubmatch(item[:i])
	if req == nil {
		return Criterion{}, fmt.Errorf("%w: %q must start with METHOD /path", ErrInvalidLine, item)
	}
	exp := expectRes.FindStringSubmatch(item[i+4:])
	if exp == nil {
		return Criterion{}, fmt.Errorf("%w: %q must end with -> STATUS[, jq check]", ErrInvalidLine, item)
	}
	if req[3] != "" && !json.Valid([]byte(req[3])) {
		return Criterion{}, fmt.Errorf("%w: %q has an invalid JSON body", ErrInvalidLine, item)
	}
	status, _ := strconv.Atoi(exp[1])
	return Criterion{Line: item, Method: req[1], Path: req[2], Body: req[3], Status: status, JQ: exp[2]}, nil
}

func Run(ctx context.Context, client *http.Client, baseURL string, cs []Criterion) []Result {
	results := make([]Result, 0, len(cs))
	for _, c := range cs {
		pass, detail := check(ctx, client, baseURL, c)
		results = append(results, Result{Criterion: c, Pass: pass, Detail: detail})
	}
	return results
}

func check(ctx context.Context, client *http.Client, baseURL string, c Criterion) (bool, string) {
	var body io.Reader
	if c.Body != "" {
		body = strings.NewReader(c.Body)
	}
	req, err := http.NewRequestWithContext(ctx, c.Method, strings.TrimRight(baseURL, "/")+c.Path, body)
	if err != nil {
		return false, err.Error()
	}
	if c.Body != "" {
		req.Header.Set("Content-Type", "application/json")
	}
	resp, err := client.Do(req)
	if err != nil {
		return false, err.Error()
	}
	defer resp.Body.Close()
	got, err := io.ReadAll(resp.Body)
	if err != nil {
		return false, err.Error()
	}

	if resp.StatusCode != c.Status {
		return false, fmt.Sprintf("got %d, body %s", resp.StatusCode, got)
	}
	if c.JQ == "" {
		return true, fmt.Sprintf("got %d", resp.StatusCode)
	}
	cmd := exec.CommandContext(ctx, "jq", "-e", c.JQ)
	cmd.Stdin = bytes.NewReader(got)
	if out, err := cmd.CombinedOutput(); err != nil {
		return false, fmt.Sprintf("jq check %q failed (%v), body %s %s", c.JQ, err, got, bytes.TrimSpace(out))
	}
	return true, fmt.Sprintf("got %d, %s", resp.StatusCode, c.JQ)
}

func Report(results []Result) (string, bool) {
	var b strings.Builder
	ok := true
	for _, r := range results {
		mark := "x"
		if !r.Pass {
			mark, ok = " ", false
		}
		fmt.Fprintf(&b, "- [%s] `%s`: %s\n", mark, r.Criterion.Line, r.Detail)
	}
	return b.String(), ok
}
