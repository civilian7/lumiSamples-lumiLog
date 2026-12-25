program Sample;

// dcc64 -NSSystem;Winapi -U..\..\clients\delphi Sample.dpr

{$APPTYPE CONSOLE}

uses
  System.SysUtils,
  LumiLogClient;

begin
  LumiLogStart('DelphiSample');

  LumiLogInfo('db', 'connected');
  LumiLogWarn('cache', 'miss ratio 41%');
  LumiLogError('http', 'request failed');
  LumiLog(llInfo, 'order', 'created', '{"id":"20261225-0032","total":48000}', 'json');
  LumiLogBytes(llDebug, 'packet', 'received 16 bytes', TBytes.Create(0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15));

  LumiLogStop;
  Writeln('sent');
end.
