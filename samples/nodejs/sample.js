// node sample.js
const lumilog = require("../../clients/nodejs/lumilog");

async function main() {
  lumilog.start("NodeSample");

  // 1. straight to the viewer
  lumilog.info("db", "connected");
  lumilog.warn("cache", "miss ratio 41%");
  lumilog.error("http", "request failed");
  lumilog.logObject(lumilog.INFO, "order", "created", { id: "20261225-0032", total: 48000 });
  lumilog.logBytes(lumilog.DEBUG, "packet", "received 16 bytes", Uint8Array.from({ length: 16 }, (_, at) => at));

  // 2. through console
  lumilog.captureConsole();
  console.warn("order %s is late", "20261225-0033");

  await lumilog.stop();
  process.stdout.write("sent\n");
}

main();
