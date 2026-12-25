// dotnet run            (the viewer must be open: bin\lumiLog.exe)
using System;
using Microsoft.Extensions.Logging;

LumiLog.Start("CSharpSample");

// 1. straight to the viewer
LumiLog.Info("db", "connected");
LumiLog.Warn("cache", "miss ratio 41%");
LumiLog.Fail("http", "request failed");
LumiLog.Log(LumiLog.Information, "order", "created",
    System.Text.Json.JsonSerializer.Serialize(new { Id = "20261225-0032", Total = 48000 }), "json");
LumiLog.LogBytes(LumiLog.Debug, "packet", "received 16 bytes", new byte[] { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15 });

// 2. through Microsoft.Extensions.Logging
using (var factory = LoggerFactory.Create(logging => logging.SetMinimumLevel(LogLevel.Trace).AddLumiLog("CSharpSample")))
{
    var logger = factory.CreateLogger("Sample.Orders");
    logger.LogInformation("order {Id} paid", "20261225-0032");
    try { throw new InvalidOperationException("stock is short"); }
    catch (Exception problem) { logger.LogError(problem, "order {Id} failed", "20261225-0033"); }
}   // disposing the factory sends what is left

Console.WriteLine("sent");
