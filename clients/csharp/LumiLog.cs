// Sends log entries to the lumiLog viewer. One file, no dependencies (.NET Framework 4.6+ / .NET 6+).
//
//   LumiLog.Start("MyApp");
//   LumiLog.Info("db", "connected");
//   LumiLog.Log(LumiLog.Error, "http", "request failed", "{\"status\":500}", "json");
//   LumiLog.Stop();   // at exit: sends what is left
//
// The thread that logs only puts the entry in a queue; a background thread sends them in batches.
// Where to: the environment variable LUMI_LOG_RELAY = pipe://name (default pipe://LumiLogRelay) or udp://host:port.
// Sensitive values (passwords, tokens, e-mail addresses, ...) are replaced by stars before they leave the program
// when LUMI_LOG_MASK=1 is set or LumiLog.Mask() is called: ../README.md
// The protocol: ../PROTOCOL.md
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Net.Sockets;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;

public static class LumiLog
{
    public const int Trace = 0, Debug = 1, Information = 2, Warning = 3, Error = 4, Fatal = 5;

    const int QueueLimit = 50000, BatchItems = 500, RetryMs = 1000;
    const int PipeBatchBytes = 256 * 1024, UdpBatchBytes = 48 * 1024;

    struct Entry { public long Seq; public DateTime Time; public int Level; public string Tag, Text, Detail, DetailType; }

    static readonly object Gate = new object();
    static readonly Queue<Entry> Waiting = new Queue<Entry>();
    static long seq, dropped;
    static string app = "", exe = "", pipeName = "LumiLogRelay", udpHost;
    static int pid, udpPort;
    static Thread sender;
    static volatile bool stopping;
    static FileStream pipe;
    static UdpClient udp;
    static volatile bool masking;

    // what MaskText replaces, in this order; the same in every client (../mask-cases.tsv)
    const string Keys = "password|passwd|pwd|secret|token|api[_-]?key|access[_-]?key|private[_-]?key|authorization|credential";
    const string Key = "((?:" + Keys + ")[A-Za-z_]*[\"']?\\s*[:=]\\s*";
    const RegexOptions Plain = RegexOptions.CultureInvariant | RegexOptions.Compiled;
    const RegexOptions AnyCase = Plain | RegexOptions.IgnoreCase;
    static readonly Regex[] Masks =
    {
        new Regex("eyJ[A-Za-z0-9_-]{5,}\\.[A-Za-z0-9_-]{5,}\\.[A-Za-z0-9_-]{5,}", Plain),
        new Regex("(^|[^A-Za-z0-9])(bearer|basic)(\\s+)[A-Za-z0-9._~+/=-]{8,}", AnyCase),
        new Regex(Key + ")\"[^\"]*\"", AnyCase),
        new Regex(Key + ")'[^']*'", AnyCase),
        new Regex(Key + "[\"']?)[^\\s\"',;&}]+", AnyCase),
        new Regex("([A-Za-z0-9._%+-])[A-Za-z0-9._%+-]*(@[A-Za-z0-9-]+(?:\\.[A-Za-z0-9-]+)+)", Plain),
        new Regex("(^|[^0-9])([0-9]{6}-[1-8])[0-9]{6}(?![0-9])", Plain),
        new Regex("(^|[^0-9])[0-9]{4}([- ])[0-9]{4}[- ][0-9]{4}([- ][0-9]{4})(?![0-9])", Plain),
        new Regex("(^|[^0-9])(01[016789][- ]?)[0-9]{3,4}([- ]?[0-9]{4})(?![0-9])", Plain),
    };
    static readonly string[] Stars =
    {
        "****", "$1$2$3****", "$1\"****\"", "$1'****'", "$1****", "$1***$2", "$1$2******", "$1****$2****$2****$3", "$1$2****$3",
    };

    public static void Start(string appName)
    {
        lock (Gate)
        {
            if (sender != null) return;
            app = appName ?? "";
            using (var self = Process.GetCurrentProcess()) { pid = self.Id; try { exe = self.MainModule.FileName; } catch { exe = ""; } }

            var target = Environment.GetEnvironmentVariable("LUMI_LOG_RELAY") ?? "";
            if (target.StartsWith("udp://", StringComparison.OrdinalIgnoreCase))
            {
                var address = target.Substring(6);
                var colon = address.LastIndexOf(':');
                udpHost = colon > 0 ? address.Substring(0, colon) : address;
                udpPort = colon > 0 && int.TryParse(address.Substring(colon + 1), out var port) ? port : 51515;
            }
            else if (target.StartsWith("pipe://", StringComparison.OrdinalIgnoreCase) && target.Length > 7)
                pipeName = target.Substring(7);

            var masked = Environment.GetEnvironmentVariable("LUMI_LOG_MASK") ?? "";
            foreach (var yes in new[] { "1", "true", "on", "yes" })
                if (masked.Equals(yes, StringComparison.OrdinalIgnoreCase)) Mask(true);

            stopping = false;
            sender = new Thread(Run) { IsBackground = true, Name = "LumiLog" };
            sender.Start();
        }
    }

    /// <summary>Sensitive values in the texts and the details are replaced by stars before they are sent.</summary>
    public static void Mask(bool on = true) { masking = on; }

    /// <summary>text with its sensitive values replaced by stars (what Mask(true) does to every entry).</summary>
    public static string MaskText(string text)
    {
        for (var i = 0; i < Masks.Length; i++) text = Masks[i].Replace(text, Stars[i]);
        return text;
    }

    /// <summary>Sends what is left (for at most a second or so) and ends the background thread.</summary>
    public static void Stop()
    {
        Thread running;
        lock (Gate) { running = sender; sender = null; stopping = true; Monitor.PulseAll(Gate); }
        if (running != null) running.Join(3000);
    }

    public static void Info(string tag, string text) { Log(Information, tag, text); }
    public static void Warn(string tag, string text) { Log(Warning, tag, text); }
    public static void Fail(string tag, string text) { Log(Error, tag, text); }

    public static void Log(int level, string tag, string text, string detail = null, string detailType = null)
    {
        lock (Gate)
        {
            if (sender == null) return;
            if (Waiting.Count >= QueueLimit) { Waiting.Dequeue(); dropped++; }
            Waiting.Enqueue(new Entry { Seq = ++seq, Time = DateTime.Now, Level = level, Tag = tag ?? "", Text = text ?? "", Detail = detail, DetailType = detailType });
            if (Waiting.Count == 1) Monitor.Pulse(Gate);
        }
    }

    /// <summary>Bytes as the detail: the viewer shows them in its hex view.</summary>
    public static void LogBytes(int level, string tag, string text, byte[] bytes)
    {
        Log(level, tag, text, Convert.ToBase64String(bytes ?? new byte[0]), "binary");
    }

    static void Run()
    {
        var hello = false;
        while (true)
        {
            lock (Gate)
            {
                while (Waiting.Count == 0 && !stopping) Monitor.Wait(Gate);
                if (Waiting.Count == 0) break;
            }

            if (!Connect())
            {
                if (stopping) break;
                Thread.Sleep(RetryMs);
                continue;
            }
            if (!hello)
            {
                hello = Send("{\"type\":\"hello\",\"app\":" + Quote(app) + ",\"pid\":" + pid + ",\"exe\":" + Quote(exe) + "}");
                if (!hello) continue;
            }

            // a batch: taken from the queue only when it has been sent. The entries are only copied under the lock
            // and written (and masked) outside it: a thread that logs never waits for that work
            var limit = udpHost != null ? UdpBatchBytes : PipeBatchBytes;
            var text = new StringBuilder();
            int count = 0, bytes = 0;
            long lost;
            Entry[] batch;
            lock (Gate)
            {
                lost = dropped;
                batch = new Entry[Math.Min(Waiting.Count, BatchItems)];
                var taken = 0;
                foreach (var entry in Waiting)
                {
                    if (taken == batch.Length) break;
                    batch[taken++] = entry;
                }
            }
            foreach (var entry in batch)
            {
                var item = Item(entry);
                var size = Encoding.UTF8.GetByteCount(item) + 1;
                if (count > 0 && (count >= BatchItems || bytes + size > limit)) break;
                if (count > 0) text.Append(',');
                text.Append(item);
                bytes += size;
                count++;
            }

            var message = "{\"type\":\"batch\",\"app\":" + Quote(app) + ",\"pid\":" + pid + ",\"dropped\":" + lost + ",\"items\":[" + text + "]}";
            if (Send(message))
                lock (Gate)
                {
                    // the queue may have dropped some of these meanwhile
                    for (var i = 0; i < count && Waiting.Count > 0; i++) Waiting.Dequeue();
                    dropped -= lost;
                }
            else
            {
                hello = false;
                if (stopping) break;
                Thread.Sleep(RetryMs);
            }
        }
        Disconnect();
    }

    static bool Connect()
    {
        try
        {
            if (udpHost != null) { if (udp == null) udp = new UdpClient(udpHost, udpPort); return true; }
            if (pipe == null) pipe = new FileStream(@"\\.\pipe\" + pipeName, FileMode.Open, FileAccess.Write, FileShare.ReadWrite, 1);
            return true;
        }
        catch { Disconnect(); return false; }
    }

    static void Disconnect()
    {
        try { if (pipe != null) pipe.Dispose(); } catch { }
        try { if (udp != null) udp.Close(); } catch { }
        pipe = null; udp = null;
    }

    // one write is one message
    static bool Send(string message)
    {
        try
        {
            var bytes = Encoding.UTF8.GetBytes(message);
            if (udp != null) udp.Send(bytes, bytes.Length);
            else { pipe.Write(bytes, 0, bytes.Length); pipe.Flush(); }
            return true;
        }
        catch { Disconnect(); return false; }
    }

    static string Item(Entry entry)
    {
        string line = entry.Text, detail = entry.Detail;
        if (masking)
        {
            line = MaskText(line);
            if (detail != null && entry.DetailType != "binary") detail = MaskText(detail);
        }
        var text = new StringBuilder();
        text.Append("{\"seq\":").Append(entry.Seq)
            .Append(",\"time\":\"").Append(entry.Time.ToString("yyyy-MM-dd'T'HH:mm:ss.fffzzz")).Append('"')
            .Append(",\"level\":").Append(entry.Level)
            .Append(",\"tag\":").Append(Quote(entry.Tag))
            .Append(",\"text\":").Append(Quote(line));
        if (!string.IsNullOrEmpty(detail))
        {
            text.Append(",\"detail\":").Append(Quote(detail));
            if (!string.IsNullOrEmpty(entry.DetailType)) text.Append(",\"detailType\":").Append(Quote(entry.DetailType));
        }
        return text.Append('}').ToString();
    }

    static string Quote(string value)
    {
        var text = new StringBuilder(value.Length + 2).Append('"');
        foreach (var letter in value)
            switch (letter)
            {
                case '"': text.Append("\\\""); break;
                case '\\': text.Append("\\\\"); break;
                case '\n': text.Append("\\n"); break;
                case '\r': text.Append("\\r"); break;
                case '\t': text.Append("\\t"); break;
                default:
                    if (letter < ' ') text.Append("\\u").Append(((int)letter).ToString("x4")); else text.Append(letter);
                    break;
            }
        return text.Append('"').ToString();
    }
}
