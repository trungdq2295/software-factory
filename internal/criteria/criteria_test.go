package criteria

import (
	"context"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"reflect"
	"strings"
	"testing"
)

const issue = `Users can deposit money.

## Acceptance criteria
- POST /accounts {"owner":"an"} -> 201
- GET /accounts/1 -> 200, .balance == 0

## Notes
- not a criterion
`

func TestParse(t *testing.T) {
	got, err := Parse(issue)
	if err != nil {
		t.Fatalf("Parse: %v", err)
	}
	want := []Criterion{
		{Line: `POST /accounts {"owner":"an"} -> 201`, Method: "POST", Path: "/accounts", Body: `{"owner":"an"}`, Status: 201},
		{Line: `GET /accounts/1 -> 200, .balance == 0`, Method: "GET", Path: "/accounts/1", Status: 200, JQ: ".balance == 0"},
	}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("got %+v\nwant %+v", got, want)
	}
}

func TestParseHeadingCaseAndCRLF(t *testing.T) {
	got, err := Parse("### acceptance Criteria\r\n* GET /healthz -> 200\r\n")
	if err != nil {
		t.Fatalf("Parse: %v", err)
	}
	if len(got) != 1 || got[0].Path != "/healthz" {
		t.Fatalf("got %+v", got)
	}
}

func TestParseErrors(t *testing.T) {
	cases := map[string]struct {
		body string
		want error
	}{
		"no section":       {"just text", ErrNoSection},
		"empty section":    {"## Acceptance criteria\n\n## Next", ErrEmpty},
		"prose line":       {"## Acceptance criteria\nit works well", ErrInvalidLine},
		"no arrow":         {"## Acceptance criteria\n- GET /x 200", ErrInvalidLine},
		"bad method":       {"## Acceptance criteria\n- FETCH /x -> 200", ErrInvalidLine},
		"path not rooted":  {"## Acceptance criteria\n- GET x -> 200", ErrInvalidLine},
		"bad status":       {"## Acceptance criteria\n- GET /x -> ok", ErrInvalidLine},
		"bad json":         {"## Acceptance criteria\n- POST /x {owner} -> 201", ErrInvalidLine},
		"ui not supported": {"## Acceptance criteria\n- UI: open / -> sees \"MiniBank\"", ErrUnsupported},
	}
	for name, c := range cases {
		t.Run(name, func(t *testing.T) {
			_, err := Parse(c.body)
			if !errors.Is(err, c.want) {
				t.Fatalf("got %v, want %v", err, c.want)
			}
		})
	}
}

func TestRun(t *testing.T) {
	var gotBody, gotType string
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.Method + " " + r.URL.Path {
		case "POST /accounts":
			b, _ := io.ReadAll(r.Body)
			gotBody, gotType = string(b), r.Header.Get("Content-Type")
			w.WriteHeader(201)
			io.WriteString(w, `{"id":1}`)
		case "GET /accounts/1":
			io.WriteString(w, `{"id":1,"balance":0}`)
		default:
			w.WriteHeader(404)
		}
	}))
	defer srv.Close()

	cs := []Criterion{
		{Line: "a", Method: "POST", Path: "/accounts", Body: `{"owner":"an"}`, Status: 201},
		{Line: "b", Method: "GET", Path: "/accounts/1", Status: 200, JQ: ".balance == 0"},
		{Line: "c", Method: "GET", Path: "/accounts/1", Status: 201},
		{Line: "d", Method: "GET", Path: "/accounts/1", Status: 200, JQ: ".balance == 5"},
		{Line: "e", Method: "GET", Path: "/accounts/1", Status: 200, JQ: ".["},
	}
	results := Run(context.Background(), srv.Client(), srv.URL, cs)

	if gotBody != `{"owner":"an"}` || gotType != "application/json" {
		t.Errorf("request body %q, content type %q", gotBody, gotType)
	}
	wantPass := []bool{true, true, false, false, false}
	if len(results) != len(wantPass) {
		t.Fatalf("got %d results, want %d", len(results), len(wantPass))
	}
	for i, r := range results {
		if r.Pass != wantPass[i] {
			t.Errorf("%s: pass %v, want %v (%s)", r.Criterion.Line, r.Pass, wantPass[i], r.Detail)
		}
	}
	if !strings.Contains(results[2].Detail, "got 200") {
		t.Errorf("status mismatch detail: %q", results[2].Detail)
	}
}

func TestRunServerDown(t *testing.T) {
	srv := httptest.NewServer(http.NotFoundHandler())
	url := srv.URL
	srv.Close()

	results := Run(context.Background(), http.DefaultClient, url, []Criterion{{Line: "a", Method: "GET", Path: "/", Status: 200}})
	if len(results) != 1 || results[0].Pass {
		t.Fatalf("got %+v, want one failed result", results)
	}
}

func TestReport(t *testing.T) {
	results := []Result{
		{Criterion: Criterion{Line: "GET /a -> 200"}, Pass: true, Detail: "got 200"},
		{Criterion: Criterion{Line: "GET /b -> 200"}, Pass: false, Detail: "got 500, body {}"},
	}
	got, ok := Report(results)
	want := "- [x] `GET /a -> 200`: got 200\n- [ ] `GET /b -> 200`: got 500, body {}\n"
	if ok || got != want {
		t.Fatalf("got ok=%v\n%s\nwant ok=false\n%s", ok, got, want)
	}
	if _, ok := Report(results[:1]); !ok {
		t.Fatal("all passed, want ok=true")
	}
}

func TestScenarios(t *testing.T) {
	issue := "As a customer I want to deposit.\n\n## Acceptance criteria\nScenario: deposit adds to the balance\n  Given a customer \"An\" with balance ₫0\n  When An deposits ₫100\n\n## Notes\nnot part of it\n"
	got, ok, err := Scenarios(issue)
	want := "Feature: Acceptance criteria\n\nScenario: deposit adds to the balance\n  Given a customer \"An\" with balance ₫0\n  When An deposits ₫100\n"
	if err != nil || !ok || got != want {
		t.Fatalf("got %q ok=%v err=%v\nwant %q", got, ok, err, want)
	}
}

func TestScenariosHTTPLines(t *testing.T) {
	_, ok, err := Scenarios(issue)
	if err != nil || ok {
		t.Fatalf("HTTP criteria: ok=%v err=%v, want ok=false", ok, err)
	}
	if _, _, err := Scenarios("no criteria"); !errors.Is(err, ErrNoSection) {
		t.Fatalf("got %v, want ErrNoSection", err)
	}
}
