//! Sends log entries to the lumiLog viewer. One file, no dependencies (std only): add it as a module.
//!
//! ```ignore
//! mod lumilog;
//! lumilog::start("MyApp");
//! lumilog::info("db", "connected");
//! lumilog::log(lumilog::ERROR, "http", "request failed", Some("{\"status\":500}"), Some("json"));
//! lumilog::stop(); // at exit: sends what is left
//! ```
//!
//! The thread that logs only puts the entry in a queue; a background thread sends them in batches.
//! Where to: the environment variable LUMI_LOG_RELAY = pipe://name (default pipe://LumiLogRelay) or udp://host:port.
//! Sensitive values (passwords, tokens, e-mail addresses, ...) are replaced by stars before they leave the program
//! when LUMI_LOG_MASK=1 is set or mask(true) is called: ../README.md
//! The time is sent in UTC (the viewer shows it in its own zone). The protocol: ../PROTOCOL.md
#![allow(dead_code)]

use std::collections::VecDeque;
use std::fs::{File, OpenOptions};
use std::io::Write;
use std::net::UdpSocket;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Condvar, Mutex, OnceLock};
use std::thread::{self, JoinHandle};
use std::time::{Duration, SystemTime, UNIX_EPOCH};

pub const TRACE: u8 = 0;
pub const DEBUG: u8 = 1;
pub const INFO: u8 = 2;
pub const WARN: u8 = 3;
pub const ERROR: u8 = 4;
pub const FATAL: u8 = 5;

const QUEUE_LIMIT: usize = 50_000;
const BATCH_ITEMS: usize = 500;
const PIPE_BATCH_BYTES: usize = 256 * 1024;
const UDP_BATCH_BYTES: usize = 48 * 1024;
const RETRY: Duration = Duration::from_millis(1000);

static MASKING: AtomicBool = AtomicBool::new(false);

#[derive(Clone)]
struct Entry {
    seq: u64,
    time: SystemTime,
    level: u8,
    tag: String,
    text: String,
    detail: Option<String>,
    detail_type: Option<String>,
}

#[derive(Default)]
struct State {
    waiting: VecDeque<Entry>,
    seq: u64,
    dropped: u64,
    running: bool,
    stopping: bool,
    app: String,
    sender: Option<JoinHandle<()>>,
}

struct Shared {
    state: Mutex<State>,
    wake: Condvar,
}

fn shared() -> &'static Shared {
    static SHARED: OnceLock<Shared> = OnceLock::new();
    SHARED.get_or_init(|| Shared { state: Mutex::new(State::default()), wake: Condvar::new() })
}

enum Target {
    Pipe(String),
    Udp(String),
}

enum Link {
    Pipe(File),
    Udp(UdpSocket),
}

pub fn start(app: &str) {
    let mut state = shared().state.lock().unwrap();
    if state.running {
        return;
    }
    state.running = true;
    state.stopping = false;
    state.app = app.to_string();

    let relay = std::env::var("LUMI_LOG_RELAY").unwrap_or_default();
    let lower = relay.to_lowercase();
    let target = if lower.starts_with("udp://") {
        let address = &relay[6..];
        Target::Udp(if address.contains(':') { address.to_string() } else { format!("{address}:51515") })
    } else if lower.starts_with("pipe://") && relay.len() > 7 {
        Target::Pipe(relay[7..].to_string())
    } else {
        Target::Pipe("LumiLogRelay".to_string())
    };

    let masked = std::env::var("LUMI_LOG_MASK").unwrap_or_default().to_lowercase();
    if matches!(masked.as_str(), "1" | "true" | "on" | "yes") {
        mask(true);
    }

    let app = state.app.clone();
    state.sender = Some(thread::Builder::new().name("lumilog".into()).spawn(move || run(app, target)).unwrap());
}

/// Sends what is left and ends the background thread.
pub fn stop() {
    let sender = {
        let mut state = shared().state.lock().unwrap();
        state.stopping = true;
        state.running = false;
        shared().wake.notify_all();
        state.sender.take()
    };
    if let Some(sender) = sender {
        let _ = sender.join();
    }
}

pub fn info(tag: &str, text: &str) {
    log(INFO, tag, text, None, None);
}

pub fn warn(tag: &str, text: &str) {
    log(WARN, tag, text, None, None);
}

pub fn error(tag: &str, text: &str) {
    log(ERROR, tag, text, None, None);
}

pub fn log(level: u8, tag: &str, text: &str, detail: Option<&str>, detail_type: Option<&str>) {
    let mut state = shared().state.lock().unwrap();
    if !state.running {
        return;
    }
    if state.waiting.len() >= QUEUE_LIMIT {
        state.waiting.pop_front();
        state.dropped += 1;
    }
    state.seq += 1;
    let seq = state.seq;
    state.waiting.push_back(Entry {
        seq,
        time: SystemTime::now(),
        level,
        tag: tag.to_string(),
        text: text.to_string(),
        detail: detail.map(str::to_string),
        detail_type: detail_type.map(str::to_string),
    });
    if state.waiting.len() == 1 {
        shared().wake.notify_all();
    }
}

/// Bytes as the detail: the viewer shows them in its hex view.
pub fn log_bytes(level: u8, tag: &str, text: &str, bytes: &[u8]) {
    log(level, tag, text, Some(&base64(bytes)), Some("binary"));
}

/// Sensitive values in the texts and the details are replaced by stars before they are sent.
pub fn mask(on: bool) {
    MASKING.store(on, Ordering::Relaxed);
}

/// text with its sensitive values replaced by stars (what mask(true) does to every entry).
pub fn mask_text(text: &str) -> String {
    // what is replaced, in this order; the same in every client (../mask-cases.tsv)
    const RULES: [Rule; 9] =
        [mask_jwt, mask_scheme, mask_double_quoted, mask_single_quoted, mask_value, mask_mail, mask_person, mask_card, mask_phone];
    let mut letters: Vec<char> = text.chars().collect();
    for rule in RULES {
        let mut out = Vec::with_capacity(letters.len());
        let mut at = 0;
        while at < letters.len() {
            match rule(&letters, at, &mut out) {
                Some(end) => at = end,
                None => {
                    out.push(letters[at]);
                    at += 1;
                }
            }
        }
        letters = out;
    }
    letters.into_iter().collect()
}

// A rule is a regular expression written by hand (no dependencies): it tries to match at one place only,
// and when it does it writes the replacement and returns where the match ends. Letters and digits are ASCII.
type Rule = fn(text: &[char], at: usize, out: &mut Vec<char>) -> Option<usize>;

// eyJ[A-Za-z0-9_-]{5,}\.[A-Za-z0-9_-]{5,}\.[A-Za-z0-9_-]{5,}  ->  ****
fn mask_jwt(text: &[char], at: usize, out: &mut Vec<char>) -> Option<usize> {
    let part = |letter: char| letter.is_ascii_alphanumeric() || letter == '_' || letter == '-';
    let mut end = word(text, at, "eyJ", false)?;
    for section in 0..3 {
        if section > 0 {
            end = one(text, end, |letter| letter == '.')?;
        }
        end = span(text, end, part, 5)?;
    }
    stars(out, 4);
    Some(end)
}

// (?i)(^|[^A-Za-z0-9])(bearer|basic)(\s+)[A-Za-z0-9._~+/=-]{8,}  ->  \1\2\3****
fn mask_scheme(text: &[char], at: usize, out: &mut Vec<char>) -> Option<usize> {
    for &from in starts(text, at, |letter| letter.is_ascii_alphanumeric()).iter().flatten() {
        let Some(name) = word(text, from, "bearer", true).or_else(|| word(text, from, "basic", true)) else { continue };
        let Some(value) = span(text, name, space, 1) else { continue };
        let Some(end) = span(text, value, |letter| letter.is_ascii_alphanumeric() || "._~+/=-".contains(letter), 8) else { continue };
        out.extend(&text[at..value]);
        stars(out, 4);
        return Some(end);
    }
    None
}

// (?i)((?:KEYS)[A-Za-z_]*["']?\s*[:=]\s*)"[^"]*"  ->  \1"****"
fn mask_double_quoted(text: &[char], at: usize, out: &mut Vec<char>) -> Option<usize> {
    mask_quoted(text, at, out, '"')
}

// (?i)((?:KEYS)[A-Za-z_]*["']?\s*[:=]\s*)'[^']*'  ->  \1'****'
fn mask_single_quoted(text: &[char], at: usize, out: &mut Vec<char>) -> Option<usize> {
    mask_quoted(text, at, out, '\'')
}

fn mask_quoted(text: &[char], at: usize, out: &mut Vec<char>, mark: char) -> Option<usize> {
    let value = one(text, assignment(text, at)?, |letter| letter == mark)?;
    let end = one(text, span(text, value, |letter| letter != mark, 0)?, |letter| letter == mark)?;
    out.extend(&text[at..value]);
    stars(out, 4);
    out.push(mark);
    Some(end)
}

// (?i)((?:KEYS)[A-Za-z_]*["']?\s*[:=]\s*["']?)[^\s"',;&}]+  ->  \1****
fn mask_value(text: &[char], at: usize, out: &mut Vec<char>) -> Option<usize> {
    let mark = assignment(text, at)?;
    let value = one(text, mark, |letter| letter == '"' || letter == '\'').unwrap_or(mark);
    let end = span(text, value, |letter| !space(letter) && !"\"',;&}".contains(letter), 1)?;
    out.extend(&text[at..value]);
    stars(out, 4);
    Some(end)
}

// ([A-Za-z0-9._%+-])[A-Za-z0-9._%+-]*(@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+)  ->  \1***\2
fn mask_mail(text: &[char], at: usize, out: &mut Vec<char>) -> Option<usize> {
    let label = |letter: char| letter.is_ascii_alphanumeric() || letter == '-';
    let name = span(text, at, |letter| letter.is_ascii_alphanumeric() || "._%+-".contains(letter), 1)?;
    let domain = || {
        let mut end = span(text, one(text, name, |letter| letter == '@')?, label, 1)?;
        let mut dots = 0;
        while let Some(next) = one(text, end, |letter| letter == '.').and_then(|next| span(text, next, label, 1)) {
            end = next;
            dots += 1;
        }
        Some(end).filter(|_| dots > 0)
    };
    match domain() {
        Some(end) => {
            out.push(text[at]);
            stars(out, 3);
            out.extend(&text[name..end]);
            Some(end)
        }
        // no address ends this name, so none starts inside it either: the whole name is passed at once
        None => {
            out.extend(&text[at..name]);
            Some(name)
        }
    }
}

// (^|[^0-9])([0-9]{6}-[1-8])[0-9]{6}(?![0-9])  ->  \1\2******
fn mask_person(text: &[char], at: usize, out: &mut Vec<char>) -> Option<usize> {
    for &from in starts(text, at, digit).iter().flatten() {
        let Some(shown) = run_of(text, from, 6)
            .and_then(|birth| one(text, birth, |letter| letter == '-'))
            .and_then(|dash| one(text, dash, |letter| ('1'..='8').contains(&letter)))
        else {
            continue;
        };
        let Some(hidden) = run_of(text, shown, 6) else { continue };
        let Some(end) = no_digit(text, hidden) else { continue };
        out.extend(&text[at..shown]);
        stars(out, 6);
        return Some(end);
    }
    None
}

// (^|[^0-9])[0-9]{4}([- ])[0-9]{4}[- ][0-9]{4}([- ][0-9]{4})(?![0-9])  ->  \1****\2****\2****\3
fn mask_card(text: &[char], at: usize, out: &mut Vec<char>) -> Option<usize> {
    let gap = |letter: char| letter == '-' || letter == ' ';
    for &from in starts(text, at, digit).iter().flatten() {
        let Some(second) = run_of(text, from, 4).and_then(|end| one(text, end, gap)) else { continue };
        let Some(third) = run_of(text, second, 4).and_then(|end| one(text, end, gap)) else { continue };
        let Some(shown) = run_of(text, third, 4) else { continue };
        let Some(end) = one(text, shown, gap).and_then(|last| run_of(text, last, 4)).and_then(|end| no_digit(text, end)) else {
            continue;
        };
        out.extend(&text[at..from]);
        for _ in 0..3 {
            stars(out, 4);
            out.push(text[second - 1]);
        }
        out.pop();
        out.extend(&text[shown..end]);
        return Some(end);
    }
    None
}

// (^|[^0-9])(01[016789][- ]?)[0-9]{3,4}([- ]?[0-9]{4})(?![0-9])  ->  \1\2****\3
fn mask_phone(text: &[char], at: usize, out: &mut Vec<char>) -> Option<usize> {
    let gap = |letter: char| letter == '-' || letter == ' ';
    for &from in starts(text, at, digit).iter().flatten() {
        let Some(prefix) = word(text, from, "01", false).and_then(|end| one(text, end, |letter| "016789".contains(letter))) else {
            continue;
        };
        let hidden = one(text, prefix, gap).unwrap_or(prefix);
        // greedy: four digits first, then three
        for count in [4, 3] {
            let Some(shown) = run_of(text, hidden, count) else { continue };
            let Some(end) = run_of(text, one(text, shown, gap).unwrap_or(shown), 4).and_then(|end| no_digit(text, end)) else {
                continue;
            };
            out.extend(&text[at..hidden]);
            stars(out, 4);
            out.extend(&text[shown..end]);
            return Some(end);
        }
    }
    None
}

// (?:password|passwd|pwd|secret|token|api[_-]?key|access[_-]?key|private[_-]?key|authorization|credential)[A-Za-z_]*["']?\s*[:=]\s*
fn assignment(text: &[char], at: usize) -> Option<usize> {
    const PLAIN: [&str; 7] = ["password", "passwd", "pwd", "secret", "token", "authorization", "credential"];
    const WITH_KEY: [&str; 3] = ["api", "access", "private"];
    let key = PLAIN.iter().find_map(|name| word(text, at, name, true)).or_else(|| {
        let name = WITH_KEY.iter().find_map(|name| word(text, at, name, true))?;
        word(text, one(text, name, |letter| letter == '_' || letter == '-').unwrap_or(name), "key", true)
    })?;
    let name = span(text, key, |letter| letter.is_ascii_alphabetic() || letter == '_', 0)?;
    let mark = one(text, name, |letter| letter == '"' || letter == '\'').unwrap_or(name);
    let sign = one(text, span(text, mark, space, 0)?, |letter| letter == ':' || letter == '=')?;
    span(text, sign, space, 0)
}

// (^|[^...]): where the rest may start, in the order a regular expression tries them
fn starts(text: &[char], at: usize, inside: fn(char) -> bool) -> [Option<usize>; 2] {
    [Some(at).filter(|_| at == 0), Some(at + 1).filter(|_| !inside(text[at]))]
}

// (?![0-9]): the match may end here (nothing is taken)
fn no_digit(text: &[char], at: usize) -> Option<usize> {
    match text.get(at) {
        Some(letter) if digit(*letter) => None,
        _ => Some(at),
    }
}

// the literal word: where it ends
fn word(text: &[char], at: usize, word: &str, any_case: bool) -> Option<usize> {
    let mut end = at;
    for letter in word.chars() {
        let found = *text.get(end)?;
        if found != letter && !(any_case && found.to_ascii_lowercase() == letter) {
            return None;
        }
        end += 1;
    }
    Some(end)
}

// one character of a class: where it ends
fn one(text: &[char], at: usize, fits: impl Fn(char) -> bool) -> Option<usize> {
    text.get(at).filter(|letter| fits(**letter)).map(|_| at + 1)
}

// as many characters of a class as there are, at least `least`: where they end
fn span(text: &[char], at: usize, fits: impl Fn(char) -> bool, least: usize) -> Option<usize> {
    let count = text[at.min(text.len())..].iter().take_while(|letter| fits(**letter)).count();
    Some(at + count).filter(|_| count >= least)
}

// [0-9]{count}: where they end
fn run_of(text: &[char], at: usize, count: usize) -> Option<usize> {
    let end = at + count;
    Some(end).filter(|_| end <= text.len() && text[at..end].iter().all(|letter| digit(*letter)))
}

fn digit(letter: char) -> bool {
    letter.is_ascii_digit()
}

// \s as the other clients have it: the white space of Unicode and the four separators 1C..1F
fn space(letter: char) -> bool {
    letter.is_whitespace() || ('\x1c'..='\x1f').contains(&letter)
}

fn stars(out: &mut Vec<char>, count: usize) {
    out.extend(std::iter::repeat('*').take(count));
}

fn run(app: String, target: Target) {
    let pid = std::process::id();
    let exe = std::env::current_exe().map(|path| path.display().to_string()).unwrap_or_default();
    let limit = match target {
        Target::Udp(_) => UDP_BATCH_BYTES,
        Target::Pipe(_) => PIPE_BATCH_BYTES,
    };
    let mut link: Option<Link> = None;
    let mut hello = false;

    loop {
        {
            let mut state = shared().state.lock().unwrap();
            while state.waiting.is_empty() && !state.stopping {
                state = shared().wake.wait(state).unwrap();
            }
            if state.waiting.is_empty() {
                break;
            }
        }

        if link.is_none() {
            link = connect(&target);
            hello = false;
        }
        if link.is_none() {
            if stopping() {
                break;
            }
            thread::sleep(RETRY);
            continue;
        }
        if !hello {
            let message = format!("{{\"type\":\"hello\",\"app\":{},\"pid\":{pid},\"exe\":{}}}", quote(&app), quote(&exe));
            if !send(&mut link, &message) {
                continue;
            }
            hello = true;
        }

        // a batch: taken from the queue only when it has been sent. The entries are only copied under the lock
        // and written (and masked) outside it: a thread that logs never waits for that work
        let (batch, lost) = {
            let state = shared().state.lock().unwrap();
            (state.waiting.iter().take(BATCH_ITEMS).cloned().collect::<Vec<Entry>>(), state.dropped)
        };
        let mut items = String::new();
        let mut count = 0;
        for entry in batch.iter() {
            let one = item(entry);
            if count > 0 && (count >= BATCH_ITEMS || items.len() + one.len() + 1 > limit) {
                break;
            }
            if count > 0 {
                items.push(',');
            }
            items.push_str(&one);
            count += 1;
        }

        let message = format!(
            "{{\"type\":\"batch\",\"app\":{},\"pid\":{pid},\"dropped\":{lost},\"items\":[{items}]}}",
            quote(&app)
        );
        if send(&mut link, &message) {
            let mut state = shared().state.lock().unwrap();
            // the queue may have dropped some of these meanwhile
            for _ in 0..count {
                if state.waiting.pop_front().is_none() {
                    break;
                }
            }
            state.dropped -= lost;
        } else {
            if stopping() {
                break;
            }
            thread::sleep(RETRY);
        }
    }
}

fn stopping() -> bool {
    shared().state.lock().unwrap().stopping
}

fn connect(target: &Target) -> Option<Link> {
    match target {
        Target::Pipe(name) => OpenOptions::new().write(true).open(format!(r"\\.\pipe\{name}")).ok().map(Link::Pipe),
        Target::Udp(address) => {
            let socket = UdpSocket::bind("0.0.0.0:0").ok()?;
            socket.connect(address).ok()?;
            Some(Link::Udp(socket))
        }
    }
}

// one write is one message
fn send(link: &mut Option<Link>, message: &str) -> bool {
    let sent = match link {
        Some(Link::Pipe(pipe)) => pipe.write(message.as_bytes()).map(|written| written == message.len()).unwrap_or(false),
        Some(Link::Udp(socket)) => socket.send(message.as_bytes()).is_ok(),
        None => false,
    };
    if !sent {
        *link = None;
    }
    sent
}

fn item(entry: &Entry) -> String {
    let masking = MASKING.load(Ordering::Relaxed);
    let hide = |value: &str| if masking { mask_text(value) } else { value.to_string() };
    let mut text = format!(
        "{{\"seq\":{},\"time\":\"{}\",\"level\":{},\"tag\":{},\"text\":{}",
        entry.seq,
        iso_time(entry.time),
        entry.level,
        quote(&entry.tag),
        quote(&hide(&entry.text))
    );
    if let Some(detail) = entry.detail.as_deref().filter(|detail| !detail.is_empty()) {
        let binary = entry.detail_type.as_deref() == Some("binary");
        text.push_str(&format!(",\"detail\":{}", if binary { quote(detail) } else { quote(&hide(detail)) }));
        if let Some(kind) = entry.detail_type.as_deref().filter(|kind| !kind.is_empty()) {
            text.push_str(&format!(",\"detailType\":{}", quote(kind)));
        }
    }
    text.push('}');
    text
}

fn quote(value: &str) -> String {
    let mut text = String::with_capacity(value.len() + 2);
    text.push('"');
    for letter in value.chars() {
        match letter {
            '"' => text.push_str("\\\""),
            '\\' => text.push_str("\\\\"),
            '\n' => text.push_str("\\n"),
            '\r' => text.push_str("\\r"),
            '\t' => text.push_str("\\t"),
            letter if (letter as u32) < 0x20 => text.push_str(&format!("\\u{:04x}", letter as u32)),
            letter => text.push(letter),
        }
    }
    text.push('"');
    text
}

/// yyyy-mm-ddThh:mm:ss.mmmZ, in UTC (the days-to-date arithmetic of the civil calendar)
fn iso_time(time: SystemTime) -> String {
    let since = time.duration_since(UNIX_EPOCH).unwrap_or_default();
    let seconds = since.as_secs() as i64;
    let days = seconds.div_euclid(86_400);
    let of_day = seconds.rem_euclid(86_400);

    let shifted = days + 719_468;
    let era = shifted.div_euclid(146_097);
    let day_of_era = shifted.rem_euclid(146_097);
    let year_of_era = (day_of_era - day_of_era / 1_460 + day_of_era / 36_524 - day_of_era / 146_096) / 365;
    let day_of_year = day_of_era - (365 * year_of_era + year_of_era / 4 - year_of_era / 100);
    let month_part = (5 * day_of_year + 2) / 153;
    let day = day_of_year - (153 * month_part + 2) / 5 + 1;
    let month = if month_part < 10 { month_part + 3 } else { month_part - 9 };
    let year = year_of_era + era * 400 + if month <= 2 { 1 } else { 0 };

    format!(
        "{year:04}-{month:02}-{day:02}T{:02}:{:02}:{:02}.{:03}Z",
        of_day / 3_600,
        of_day % 3_600 / 60,
        of_day % 60,
        since.subsec_millis()
    )
}

fn base64(bytes: &[u8]) -> String {
    const LETTERS: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut text = String::with_capacity(bytes.len().div_ceil(3) * 4);
    for chunk in bytes.chunks(3) {
        let group = (chunk[0] as u32) << 16 | (*chunk.get(1).unwrap_or(&0) as u32) << 8 | *chunk.get(2).unwrap_or(&0) as u32;
        text.push(LETTERS[(group >> 18) as usize & 63] as char);
        text.push(LETTERS[(group >> 12) as usize & 63] as char);
        text.push(if chunk.len() > 1 { LETTERS[(group >> 6) as usize & 63] as char } else { '=' });
        text.push(if chunk.len() > 2 { LETTERS[group as usize & 63] as char } else { '=' });
    }
    text
}
