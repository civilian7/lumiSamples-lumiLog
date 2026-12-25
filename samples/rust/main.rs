// rustc main.rs -o sample.exe && sample.exe
#[path = "../../clients/rust/lumilog.rs"]
mod lumilog;

fn main() {
    lumilog::start("RustSample");

    lumilog::info("db", "connected");
    lumilog::warn("cache", "miss ratio 41%");
    lumilog::error("http", "request failed");
    lumilog::log(lumilog::INFO, "order", "created", Some("{\"id\":\"20261225-0032\",\"total\":48000}"), Some("json"));
    lumilog::log_bytes(lumilog::DEBUG, "packet", "received 16 bytes", &[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]);

    lumilog::stop();
    println!("sent");
}
