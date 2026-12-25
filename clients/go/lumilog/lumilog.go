// Package lumilog sends log entries to the lumiLog viewer. One file, the standard library only (Go 1.21+).
//
//	lumilog.Start("MyApp")
//	lumilog.Info("db", "connected")
//	lumilog.Log(lumilog.Error, "http", "request failed", `{"status":500}`, "json")
//	lumilog.Stop() // at exit: sends what is left
//
// With log/slog, nothing else changes in the program:
//
//	slog.SetDefault(slog.New(lumilog.NewHandler("MyApp", nil)))
//
// The goroutine that logs only puts the entry in a queue; another one sends them in batches.
// Where to: the environment variable LUMI_LOG_RELAY = pipe://name (default pipe://LumiLogRelay) or udp://host:port.
// Sensitive values (passwords, tokens, e-mail addresses, ...) are replaced by stars before they leave the program
// when LUMI_LOG_MASK=1 is set or Mask(true) is called: ../../README.md
// The protocol: ../../PROTOCOL.md
package lumilog

import (
	"context"
	"encoding/base64"
	"encoding/json"
	"io"
	"log/slog"
	"net"
	"os"
	"regexp"
	"strconv"
	"strings"
	"sync"
	"time"
)

// Levels.
const (
	Trace = iota
	Debug
	Information
	Warning
	Error
	Fatal
)

const (
	queueLimit     = 50000
	batchItems     = 500
	retry          = time.Second
	pipeBatchBytes = 256 * 1024
	udpBatchBytes  = 48 * 1024
)

type entry struct {
	Seq        int64  `json:"seq"`
	Time       string `json:"time"`
	Level      int    `json:"level"`
	Tag        string `json:"tag"`
	Text       string `json:"text"`
	Detail     string `json:"detail,omitempty"`
	DetailType string `json:"detailType,omitempty"`
}

var (
	gate     sync.Mutex
	wake     = sync.NewCond(&gate)
	waiting  []entry
	seq      int64
	dropped  int64
	app      string
	running  bool
	stopping bool
	done     chan struct{}
	pipeName = "LumiLogRelay"
	udpAddr  string
	out      io.WriteCloser
	masking  bool
)

// what MaskText replaces, in this order; the same in every client (../../mask-cases.tsv)
const (
	maskKeys = `((?:password|passwd|pwd|secret|token|api[_-]?key|access[_-]?key|private[_-]?key|authorization|credential)[A-Za-z_]*["']?`
	// \s of the other clients: RE2's own \s is ASCII only and has no \v
	maskSpace  = `\t\n\v\f\r\x1c-\x1f \x{85}\x{a0}\x{1680}\x{2000}-\x{200a}\x{2028}\x{2029}\x{202f}\x{205f}\x{3000}`
	maskAssign = maskKeys + `[` + maskSpace + `]*[:=][` + maskSpace + `]*`
)

var masks = []struct {
	pattern *regexp.Regexp
	stars   string
}{
	{regexp.MustCompile(`eyJ[A-Za-z0-9_-]{5,}\.[A-Za-z0-9_-]{5,}\.[A-Za-z0-9_-]{5,}`), "****"},
	{regexp.MustCompile(`(?i)(^|[^A-Za-z0-9])(bearer|basic)([` + maskSpace + `]+)[A-Za-z0-9._~+/=-]{8,}`), "${1}${2}${3}****"},
	{regexp.MustCompile(`(?i)` + maskAssign + `)"[^"]*"`), `${1}"****"`},
	{regexp.MustCompile(`(?i)` + maskAssign + `)'[^']*'`), `${1}'****'`},
	{regexp.MustCompile(`(?i)` + maskAssign + `["']?)[^` + maskSpace + `"',;&}]+`), "${1}****"},
	{regexp.MustCompile(`([A-Za-z0-9._%+-])[A-Za-z0-9._%+-]*(@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)`), "${1}***${2}"},
}

// The numbers. The other clients write them as (^|[^0-9])...(?![0-9]); RE2 has no lookahead, so here the last group
// takes the character after the number (or the end) and maskNumbers gives it back, and the text gets a space in front
// in place of ^. See maskNumbers.
var numberMasks = []struct {
	pattern *regexp.Regexp
	stars   string
}{
	{regexp.MustCompile(`([^0-9])([0-9]{6}-[1-8])[0-9]{6}([^0-9]|$)`), "${1}${2}******"},
	{regexp.MustCompile(`([^0-9])[0-9]{4}([- ])[0-9]{4}[- ][0-9]{4}([- ][0-9]{4})([^0-9]|$)`), "${1}****${2}****${2}****${3}"},
	{regexp.MustCompile(`([^0-9])(01[016789][- ]?)[0-9]{3,4}([- ]?[0-9]{4})([^0-9]|$)`), "${1}${2}****${3}"},
}

// Start starts the sending goroutine. The viewer lists the program as "app (pid)".
func Start(appName string) {
	gate.Lock()
	defer gate.Unlock()
	if running {
		return
	}
	app = appName
	target := os.Getenv("LUMI_LOG_RELAY")
	lower := strings.ToLower(target)
	if strings.HasPrefix(lower, "udp://") {
		udpAddr = target[6:]
		if !strings.Contains(udpAddr, ":") {
			udpAddr += ":51515"
		}
	} else if strings.HasPrefix(lower, "pipe://") && len(target) > 7 {
		pipeName = target[7:]
	}
	switch strings.ToLower(os.Getenv("LUMI_LOG_MASK")) {
	case "1", "true", "on", "yes":
		masking = true
	}
	running, stopping = true, false
	done = make(chan struct{})
	go run(done)
}

// Mask turns the masking on or off: sensitive values in the texts and the details are replaced by stars before they are sent.
func Mask(on bool) {
	gate.Lock()
	masking = on
	gate.Unlock()
}

// MaskText returns text with its sensitive values replaced by stars (what Mask(true) does to every entry).
func MaskText(text string) string {
	for _, mask := range masks {
		text = mask.pattern.ReplaceAllString(text, mask.stars)
	}
	for _, mask := range numberMasks {
		text = maskNumbers(text, mask.pattern, mask.stars)
	}
	return text
}

// maskNumbers replaces as ReplaceAllString would if the last group of pattern were the lookahead (?![0-9]).
// Why it is the same: "a character that is no digit, or the end" holds at exactly the places where the lookahead
// does, so the leftmost-first match is the same one, only one character longer; that character is not replaced and
// the search goes on from it, so it can begin the next match. The space in front stands for ^: a number starts
// with a digit, so the space can only be the first group, and it is taken off again at the end.
func maskNumbers(text string, pattern *regexp.Regexp, stars string) string {
	rest := " " + text
	var result []byte
	for {
		found := pattern.FindStringSubmatchIndex(rest)
		if found == nil {
			break
		}
		end := found[len(found)-2] // where the last group starts: the end of the number
		result = append(result, rest[:found[0]]...)
		result = pattern.ExpandString(result, stars, rest, found)
		rest = rest[end:]
	}
	if result == nil {
		return text
	}
	return string(append(result, rest...)[1:])
}

// Stop sends what is left (for at most a few seconds) and ends the sending goroutine.
func Stop() {
	gate.Lock()
	if !running {
		gate.Unlock()
		return
	}
	running, stopping = false, true
	finished := done
	wake.Broadcast()
	gate.Unlock()
	select {
	case <-finished:
	case <-time.After(3 * time.Second):
	}
}

// Info logs at INFO.
func Info(tag, text string) { Log(Information, tag, text, "", "") }

// Warn logs at WARN.
func Warn(tag, text string) { Log(Warning, tag, text, "", "") }

// Fail logs at ERROR.
func Fail(tag, text string) { Log(Error, tag, text, "", "") }

// Log logs with a detail; detailType is json, xml, html, sql, yaml or text. Both may be empty.
func Log(level int, tag, text, detail, detailType string) {
	gate.Lock()
	defer gate.Unlock()
	if !running {
		return
	}
	if len(waiting) >= queueLimit {
		waiting = waiting[1:]
		dropped++
	}
	if detail != "" && detailType == "" {
		detailType = "text"
	}
	seq++
	waiting = append(waiting, entry{seq, time.Now().Format("2006-01-02T15:04:05.000Z07:00"), level, tag, text, detail, detailType})
	if len(waiting) == 1 {
		wake.Signal()
	}
}

// LogBytes sends bytes as the detail: the viewer shows them in its hex view.
func LogBytes(level int, tag, text string, data []byte) {
	Log(level, tag, text, base64.StdEncoding.EncodeToString(data), "binary")
}

// LogObject sends a value as the detail: the viewer shows it as indented JSON.
func LogObject(level int, tag, text string, value any) {
	data, err := json.Marshal(value)
	if err != nil {
		Log(level, tag, text, err.Error(), "text")
		return
	}
	Log(level, tag, text, string(data), "json")
}

func connect() bool {
	if out != nil {
		return true
	}
	var err error
	if udpAddr != "" {
		out, err = net.Dial("udp", udpAddr)
	} else {
		// one write is one message
		out, err = os.OpenFile(`\\.\pipe\`+pipeName, os.O_WRONLY, 0)
	}
	if err != nil {
		out = nil
		return false
	}
	return true
}

func disconnect() {
	if out != nil {
		out.Close()
		out = nil
	}
}

func send(message []byte) bool {
	if _, err := out.Write(message); err != nil {
		disconnect()
		return false
	}
	return true
}

func quote(text string) string {
	data, _ := json.Marshal(text)
	return string(data)
}

func run(finished chan struct{}) {
	defer close(finished)
	defer disconnect()
	hello := false
	pid := strconv.Itoa(os.Getpid())
	exe, _ := os.Executable()
	wait := func() bool {
		gate.Lock()
		stop := stopping
		gate.Unlock()
		if stop {
			return false
		}
		time.Sleep(retry)
		return true
	}

	for {
		gate.Lock()
		for len(waiting) == 0 && !stopping {
			wake.Wait()
		}
		empty := len(waiting) == 0
		gate.Unlock()
		if empty {
			return
		}

		if !connect() {
			if !wait() {
				return
			}
			continue
		}
		if !hello {
			hello = send([]byte(`{"type":"hello","app":` + quote(app) + `,"pid":` + pid + `,"exe":` + quote(exe) + `}`))
			if !hello {
				if !wait() {
					return
				}
				continue
			}
		}

		// a batch: taken from the queue only when it has been sent. The entries are only copied under the lock
		// and written (and masked) outside it: a goroutine that logs never waits for that work
		limit := pipeBatchBytes
		if udpAddr != "" {
			limit = udpBatchBytes
		}
		var items []string
		size := 0
		gate.Lock()
		lost := dropped
		hide := masking
		batch := append([]entry(nil), waiting[:min(len(waiting), batchItems)]...)
		gate.Unlock()
		for _, one := range batch {
			if hide {
				one.Text = MaskText(one.Text)
				if one.DetailType != "binary" {
					one.Detail = MaskText(one.Detail)
				}
			}
			data, _ := json.Marshal(one)
			if len(items) > 0 && (len(items) >= batchItems || size+len(data)+1 > limit) {
				break
			}
			items = append(items, string(data))
			size += len(data) + 1
		}

		message := `{"type":"batch","app":` + quote(app) + `,"pid":` + pid + `,"dropped":` + strconv.FormatInt(lost, 10) +
			`,"items":[` + strings.Join(items, ",") + `]}`
		if send([]byte(message)) {
			gate.Lock()
			// the queue may have dropped some of these meanwhile
			count := len(items)
			if count > len(waiting) {
				count = len(waiting)
			}
			waiting = waiting[count:]
			dropped -= lost
			gate.Unlock()
		} else {
			hello = false
			if !wait() {
				return
			}
		}
	}
}

// Handler is a slog.Handler: the attributes of a record are its detail, as JSON.
type Handler struct {
	level slog.Leveler
	attrs []slog.Attr
	group string
}

// NewHandler starts the client and returns a handler for log/slog. level may be nil (INFO and above).
func NewHandler(appName string, level slog.Leveler) *Handler {
	Start(appName)
	if level == nil {
		level = slog.LevelInfo
	}
	return &Handler{level: level}
}

// Enabled reports whether the level is logged.
func (h *Handler) Enabled(_ context.Context, level slog.Level) bool { return level >= h.level.Level() }

// Handle sends the record: the group is the tag.
func (h *Handler) Handle(_ context.Context, record slog.Record) error {
	level := Trace
	switch {
	case record.Level >= slog.LevelError+4:
		level = Fatal
	case record.Level >= slog.LevelError:
		level = Error
	case record.Level >= slog.LevelWarn:
		level = Warning
	case record.Level >= slog.LevelInfo:
		level = Information
	case record.Level >= slog.LevelDebug:
		level = Debug
	}
	values := map[string]any{}
	for _, attr := range h.attrs {
		values[attr.Key] = attr.Value.Resolve().Any()
	}
	record.Attrs(func(attr slog.Attr) bool {
		values[attr.Key] = attr.Value.Resolve().Any()
		return true
	})
	if len(values) == 0 {
		Log(level, h.group, record.Message, "", "")
	} else {
		LogObject(level, h.group, record.Message, values)
	}
	return nil
}

// WithAttrs returns a handler whose records carry the attributes too.
func (h *Handler) WithAttrs(attrs []slog.Attr) slog.Handler {
	next := *h
	next.attrs = append(append([]slog.Attr{}, h.attrs...), attrs...)
	return &next
}

// WithGroup returns a handler whose records have the name as their tag.
func (h *Handler) WithGroup(name string) slog.Handler {
	next := *h
	if h.group != "" && name != "" {
		next.group = h.group + "." + name
	} else if name != "" {
		next.group = name
	}
	return &next
}
