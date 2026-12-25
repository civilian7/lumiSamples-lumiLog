// For Microsoft.Extensions.Logging: ILogger entries go to the lumiLog viewer. Needs LumiLog.cs beside it and the
// package Microsoft.Extensions.Logging (an ASP.NET Core or a generic host project has it already).
//
//   builder.Logging.AddLumiLog("MyApp");                                  // a host
//   var factory = LoggerFactory.Create(logging => logging.AddLumiLog("MyApp"));   // or by hand
//
// The category is the tag; an exception is the detail.
using System;
using Microsoft.Extensions.Logging;

public sealed class LumiLogLoggerProvider : ILoggerProvider
{
    public LumiLogLoggerProvider(string appName) { LumiLog.Start(appName); }

    public ILogger CreateLogger(string categoryName) { return new Logger(categoryName); }

    /// <summary>Sends what is left.</summary>
    public void Dispose() { LumiLog.Stop(); }

    sealed class Logger : ILogger
    {
        readonly string category;

        public Logger(string categoryName) { category = categoryName; }

        public IDisposable BeginScope<TState>(TState state) { return null; }

        public bool IsEnabled(LogLevel logLevel) { return logLevel != LogLevel.None; }

        public void Log<TState>(LogLevel logLevel, EventId eventId, TState state, Exception exception, Func<TState, Exception, string> formatter)
        {
            if (logLevel == LogLevel.None) return;
            // LogLevel: Trace 0, Debug 1, Information 2, Warning 3, Error 4, Critical 5: the viewer's own numbers
            var text = formatter != null ? formatter(state, exception) : Convert.ToString(state);
            LumiLog.Log((int)logLevel, category, text, exception == null ? null : exception.ToString(), exception == null ? null : "text");
        }
    }
}

public static class LumiLogLoggingExtensions
{
    public static ILoggingBuilder AddLumiLog(this ILoggingBuilder builder, string appName)
    {
        builder.AddProvider(new LumiLogLoggerProvider(appName));
        return builder;
    }
}
