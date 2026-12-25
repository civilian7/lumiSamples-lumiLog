// Sends log entries to the lumiLog viewer. One file, no dependencies (Java 8+).
//
//   LumiLog.start("MyApp");
//   LumiLog.info("db", "connected");
//   LumiLog.log(LumiLog.ERROR, "http", "request failed", "{\"status\":500}", "json");
//   LumiLog.stop();   // at exit: sends what is left
//
// The thread that logs only puts the entry in a queue; a background thread sends them in batches.
// Where to: the environment variable LUMI_LOG_RELAY = pipe://name (default pipe://LumiLogRelay) or udp://host:port.
// Sensitive values (passwords, tokens, e-mail addresses, ...) are replaced by stars before they leave the program
// when LUMI_LOG_MASK=1 is set or LumiLog.mask(true) is called: ../README.md
// The protocol: ../PROTOCOL.md
import java.io.RandomAccessFile;
import java.net.DatagramPacket;
import java.net.DatagramSocket;
import java.net.InetAddress;
import java.nio.charset.StandardCharsets;
import java.time.OffsetDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayDeque;
import java.util.Base64;
import java.util.regex.Pattern;

public final class LumiLog {
    public static final int TRACE = 0, DEBUG = 1, INFO = 2, WARN = 3, ERROR = 4, FATAL = 5;

    private static final int QUEUE_LIMIT = 50000, BATCH_ITEMS = 500, RETRY_MS = 1000;
    private static final int PIPE_BATCH_BYTES = 256 * 1024, UDP_BATCH_BYTES = 48 * 1024;
    private static final DateTimeFormatter TIME = DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm:ss.SSSxxx");

    private static final class Entry {
        long seq; OffsetDateTime time; int level; String tag, text, detail, detailType;
    }

    private static final Object GATE = new Object();
    private static final ArrayDeque<Entry> WAITING = new ArrayDeque<>();
    private static long seq, dropped;
    private static String app = "", exe = "", pipeName = "LumiLogRelay", udpHost;
    private static long pid;
    private static int udpPort;
    private static Thread sender;
    private static boolean stopping;
    private static RandomAccessFile pipe;
    private static DatagramSocket udp;
    private static volatile boolean masking;

    // what maskText replaces, in this order; the same in every client (../mask-cases.tsv)
    private static final String KEYS = "password|passwd|pwd|secret|token|api[_-]?key|access[_-]?key|private[_-]?key|authorization|credential";
    private static final String KEY = "((?:" + KEYS + ")[A-Za-z_]*[\"']?\\s*[:=]\\s*";
    private static final Pattern[] MASKS = {
        Pattern.compile("eyJ[A-Za-z0-9_-]{5,}\\.[A-Za-z0-9_-]{5,}\\.[A-Za-z0-9_-]{5,}"),
        Pattern.compile("(^|[^A-Za-z0-9])(bearer|basic)(\\s+)[A-Za-z0-9._~+/=-]{8,}", Pattern.CASE_INSENSITIVE),
        Pattern.compile(KEY + ")\"[^\"]*\"", Pattern.CASE_INSENSITIVE),
        Pattern.compile(KEY + ")'[^']*'", Pattern.CASE_INSENSITIVE),
        Pattern.compile(KEY + "[\"']?)[^\\s\"',;&}]+", Pattern.CASE_INSENSITIVE),
        Pattern.compile("([A-Za-z0-9._%+-])[A-Za-z0-9._%+-]*(@[A-Za-z0-9-]+(?:\\.[A-Za-z0-9-]+)+)"),
        Pattern.compile("(^|[^0-9])([0-9]{6}-[1-8])[0-9]{6}(?![0-9])"),
        Pattern.compile("(^|[^0-9])[0-9]{4}([- ])[0-9]{4}[- ][0-9]{4}([- ][0-9]{4})(?![0-9])"),
        Pattern.compile("(^|[^0-9])(01[016789][- ]?)[0-9]{3,4}([- ]?[0-9]{4})(?![0-9])"),
    };
    private static final String[] STARS = {
        "****", "$1$2$3****", "$1\"****\"", "$1'****'", "$1****", "$1***$2", "$1$2******", "$1****$2****$2****$3", "$1$2****$3",
    };

    private LumiLog() { }

    public static void start(String appName) {
        synchronized (GATE) {
            if (sender != null) return;
            app = appName == null ? "" : appName;
            pid = processId();
            exe = System.getProperty("sun.java.command", "");

            String target = System.getenv("LUMI_LOG_RELAY");
            if (target == null) target = "";
            if (target.toLowerCase().startsWith("udp://")) {
                String address = target.substring(6);
                int colon = address.lastIndexOf(':');
                udpHost = colon > 0 ? address.substring(0, colon) : address;
                udpPort = 51515;
                if (colon > 0) try { udpPort = Integer.parseInt(address.substring(colon + 1)); } catch (NumberFormatException ignored) { }
            } else if (target.toLowerCase().startsWith("pipe://") && target.length() > 7)
                pipeName = target.substring(7);

            String masked = System.getenv("LUMI_LOG_MASK");
            if (masked != null && (masked.equals("1") || masked.equalsIgnoreCase("true") || masked.equalsIgnoreCase("on") || masked.equalsIgnoreCase("yes")))
                mask(true);

            stopping = false;
            sender = new Thread(LumiLog::run, "LumiLog");
            sender.setDaemon(true);
            sender.start();
        }
    }

    /** Sensitive values in the texts and the details are replaced by stars before they are sent. */
    public static void mask(boolean on) { masking = on; }

    /** text with its sensitive values replaced by stars (what mask(true) does to every entry). */
    public static String maskText(String text) {
        for (int i = 0; i < MASKS.length; i++) text = MASKS[i].matcher(text).replaceAll(STARS[i]);
        return text;
    }

    /** Sends what is left (for at most a few seconds) and ends the background thread. */
    public static void stop() {
        Thread running;
        synchronized (GATE) { running = sender; sender = null; stopping = true; GATE.notifyAll(); }
        if (running != null) try { running.join(3000); } catch (InterruptedException ignored) { Thread.currentThread().interrupt(); }
    }

    public static void info(String tag, String text) { log(INFO, tag, text, null, null); }
    public static void warn(String tag, String text) { log(WARN, tag, text, null, null); }
    public static void error(String tag, String text) { log(ERROR, tag, text, null, null); }

    public static void log(int level, String tag, String text, String detail, String detailType) {
        synchronized (GATE) {
            if (sender == null) return;
            if (WAITING.size() >= QUEUE_LIMIT) { WAITING.poll(); dropped++; }
            Entry entry = new Entry();
            entry.seq = ++seq; entry.time = OffsetDateTime.now(); entry.level = level;
            entry.tag = tag == null ? "" : tag; entry.text = text == null ? "" : text;
            entry.detail = detail; entry.detailType = detailType;
            WAITING.add(entry);
            if (WAITING.size() == 1) GATE.notifyAll();
        }
    }

    /** Bytes as the detail: the viewer shows them in its hex view. */
    public static void logBytes(int level, String tag, String text, byte[] bytes) {
        log(level, tag, text, Base64.getEncoder().encodeToString(bytes == null ? new byte[0] : bytes), "binary");
    }

    private static void run() {
        boolean hello = false;
        while (true) {
            synchronized (GATE) {
                while (WAITING.isEmpty() && !stopping) try { GATE.wait(); } catch (InterruptedException ignored) { return; }
                if (WAITING.isEmpty()) break;
            }

            if (!connect()) {
                if (stopped()) break;
                pause();
                continue;
            }
            if (!hello) {
                hello = send("{\"type\":\"hello\",\"app\":" + quote(app) + ",\"pid\":" + pid + ",\"exe\":" + quote(exe) + "}");
                if (!hello) continue;
            }

            // a batch: taken from the queue only when it has been sent. The entries are only copied under the lock
            // and written (and masked) outside it: a thread that logs never waits for that work
            int limit = udpHost != null ? UDP_BATCH_BYTES : PIPE_BATCH_BYTES;
            StringBuilder text = new StringBuilder();
            int count = 0, bytes = 0;
            long lost;
            Entry[] batch;
            synchronized (GATE) {
                lost = dropped;
                batch = new Entry[Math.min(WAITING.size(), BATCH_ITEMS)];
                int taken = 0;
                for (Entry entry : WAITING) {
                    if (taken == batch.length) break;
                    batch[taken++] = entry;
                }
            }
            for (Entry entry : batch) {
                String item = item(entry);
                int size = item.getBytes(StandardCharsets.UTF_8).length + 1;
                if (count > 0 && (count >= BATCH_ITEMS || bytes + size > limit)) break;
                if (count > 0) text.append(',');
                text.append(item);
                bytes += size;
                count++;
            }

            String message = "{\"type\":\"batch\",\"app\":" + quote(app) + ",\"pid\":" + pid + ",\"dropped\":" + lost + ",\"items\":[" + text + "]}";
            if (send(message)) {
                synchronized (GATE) {
                    // the queue may have dropped some of these meanwhile
                    for (int i = 0; i < count && !WAITING.isEmpty(); i++) WAITING.poll();
                    dropped -= lost;
                }
            } else {
                hello = false;
                if (stopped()) break;
                pause();
            }
        }
        disconnect();
    }

    private static boolean stopped() { synchronized (GATE) { return stopping; } }

    private static void pause() { try { Thread.sleep(RETRY_MS); } catch (InterruptedException ignored) { } }

    private static boolean connect() {
        try {
            if (udpHost != null) { if (udp == null) udp = new DatagramSocket(); return true; }
            if (pipe == null) pipe = new RandomAccessFile("\\\\.\\pipe\\" + pipeName, "rw");
            return true;
        } catch (Exception problem) { disconnect(); return false; }
    }

    private static void disconnect() {
        try { if (pipe != null) pipe.close(); } catch (Exception ignored) { }
        if (udp != null) udp.close();
        pipe = null; udp = null;
    }

    // one write is one message
    private static boolean send(String message) {
        try {
            byte[] bytes = message.getBytes(StandardCharsets.UTF_8);
            if (udp != null) udp.send(new DatagramPacket(bytes, bytes.length, InetAddress.getByName(udpHost), udpPort));
            else pipe.write(bytes);
            return true;
        } catch (Exception problem) { disconnect(); return false; }
    }

    private static long processId() {
        try { return Long.parseLong(java.lang.management.ManagementFactory.getRuntimeMXBean().getName().split("@")[0]); }
        catch (Exception problem) { return 0; }
    }

    private static String item(Entry entry) {
        String line = entry.text, detail = entry.detail;
        if (masking) {
            line = maskText(line);
            if (detail != null && !"binary".equals(entry.detailType)) detail = maskText(detail);
        }
        StringBuilder text = new StringBuilder();
        text.append("{\"seq\":").append(entry.seq)
            .append(",\"time\":\"").append(TIME.format(entry.time)).append('"')
            .append(",\"level\":").append(entry.level)
            .append(",\"tag\":").append(quote(entry.tag))
            .append(",\"text\":").append(quote(line));
        if (detail != null && !detail.isEmpty()) {
            text.append(",\"detail\":").append(quote(detail));
            if (entry.detailType != null && !entry.detailType.isEmpty()) text.append(",\"detailType\":").append(quote(entry.detailType));
        }
        return text.append('}').toString();
    }

    private static String quote(String value) {
        StringBuilder text = new StringBuilder(value.length() + 2).append('"');
        for (int i = 0; i < value.length(); i++) {
            char letter = value.charAt(i);
            switch (letter) {
                case '"': text.append("\\\""); break;
                case '\\': text.append("\\\\"); break;
                case '\n': text.append("\\n"); break;
                case '\r': text.append("\\r"); break;
                case '\t': text.append("\\t"); break;
                default:
                    if (letter < ' ') text.append(String.format("\\u%04x", (int) letter)); else text.append(letter);
            }
        }
        return text.append('"').toString();
    }
}
