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
//! The time is sent in UTC (the viewer shows it in its own zone). The protocol: ../PROTOCOL.md
#![allow(dead_code)]

use std::collections::VecDeque;
use std::fs::{File, OpenOptions};
use std::io::Write;
use std::net::UdpSocket;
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

        // a batch: taken from the queue only when it has been sent
        let (items, count, lost) = {
            let state = shared().state.lock().unwrap();
            let mut items = String::new();
            let mut count = 0;
            for entry in state.waiting.iter() {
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
            (items, count, state.dropped)
        };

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
    let mut text = format!(
        "{{\"seq\":{},\"time\":\"{}\",\"level\":{},\"tag\":{},\"text\":{}",
        entry.seq,
        iso_time(entry.time),
        entry.level,
        quote(&entry.tag),
        quote(&entry.text)
    );
    if let Some(detail) = entry.detail.as_deref().filter(|detail| !detail.is_empty()) {
        text.push_str(&format!(",\"detail\":{}", quote(detail)));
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
