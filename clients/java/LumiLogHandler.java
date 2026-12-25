// For java.util.logging: records go to the lumiLog viewer. Needs LumiLog.java beside it (Java 8+).
//
//   Logger.getLogger("").addHandler(new LumiLogHandler("MyApp"));   // the root logger: all loggers
//
// The logger's name is the tag; an exception's stack trace is the detail.
import java.io.PrintWriter;
import java.io.StringWriter;
import java.util.logging.Handler;
import java.util.logging.Level;
import java.util.logging.LogRecord;
import java.util.logging.SimpleFormatter;

public class LumiLogHandler extends Handler {
    public LumiLogHandler(String appName) {
        LumiLog.start(appName);
        setFormatter(new SimpleFormatter());
    }

    @Override
    public void publish(LogRecord record) {
        if (!isLoggable(record)) return;
        int value = record.getLevel().intValue();
        int level = value >= Level.SEVERE.intValue() ? LumiLog.ERROR
            : value >= Level.WARNING.intValue() ? LumiLog.WARN
            : value >= Level.INFO.intValue() ? LumiLog.INFO
            : value >= Level.FINE.intValue() ? LumiLog.DEBUG : LumiLog.TRACE;

        String detail = null;
        if (record.getThrown() != null) {
            StringWriter trace = new StringWriter();
            record.getThrown().printStackTrace(new PrintWriter(trace));
            detail = trace.toString();
        }
        String name = record.getLoggerName();
        LumiLog.log(level, name == null ? "" : name, getFormatter().formatMessage(record), detail, detail == null ? null : "text");
    }

    @Override
    public void flush() { }

    /** Sends what is left. */
    @Override
    public void close() { LumiLog.stop(); }
}
