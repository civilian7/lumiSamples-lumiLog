// javac -d out ../../clients/java/*.java Sample.java && java -cp out Sample
import java.util.logging.Level;
import java.util.logging.Logger;

public class Sample {
    public static void main(String[] args) {
        LumiLog.start("JavaSample");

        // 1. straight to the viewer
        LumiLog.info("db", "connected");
        LumiLog.warn("cache", "miss ratio 41%");
        LumiLog.error("http", "request failed");
        LumiLog.log(LumiLog.INFO, "order", "created", "{\"id\":\"20261225-0032\",\"total\":48000}", "json");
        LumiLog.logBytes(LumiLog.DEBUG, "packet", "received 16 bytes", new byte[] {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15});

        // 2. through java.util.logging
        Logger logger = Logger.getLogger("sample.orders");
        logger.addHandler(new LumiLogHandler("JavaSample"));
        logger.info("order 20261225-0032 paid");
        logger.log(Level.SEVERE, "order 20261225-0033 failed", new IllegalStateException("stock is short"));

        LumiLog.stop();
        System.out.println("sent");
    }
}
