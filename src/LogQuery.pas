unit LogQuery;

{ What is typed to search: words joined by AND, OR and NOT.

    timeout error          both words (a space is AND)
    timeout OR refused     either; also  timeout | refused
    error NOT retry        the first without the second; also  error -retry,  error !retry
    (db OR http) error     parentheses group
    "connection reset"     quotes keep a phrase together, and make a word of and, or, not
    /time(out|d out)/      a regular expression, between slashes; one that is not right is a word as typed

  NOT binds first, then AND, then OR. The words are found anywhere in the text, upper or lower case alike.
  What is typed is never wrong: a missing word or parenthesis is left out. }

interface

{$REGION 'uses'}
uses
  System.SysUtils,
  System.RegularExpressions;
{$ENDREGION}

type
  TLogQuery = record
  private type
    TNodeKind = (nkTerm, nkAnd, nkOr, nkNot, nkRegex);
    TNode = record
      Kind: TNodeKind;
      { lower case }
      Term: string;
      { of nkRegex: Term is its pattern }
      Regex: TRegEx;
      { places in FNodes; -1: none }
      Left, Right: Integer;
    end;
    TToken = record
      { 'w' a word, 'r' a regular expression, '&', '|', '!', '(', ')' }
      Kind: Char;
      Text: string;
    end;
  private
    FNodes: TArray<TNode>;
    FRoot: Integer;
    FTokens: TArray<TToken>;
    FPlace: Integer;
    procedure ReadTokens(const AText: string);
    function Add(AKind: TNodeKind; const ATerm: string; ALeft, ARight: Integer): Integer;
    function TokenKind: Char;
    function ReadOr: Integer;
    function ReadAnd: Integer;
    function ReadNot: Integer;
    function NodeMatches(ANode: Integer; const ALowerText: string): Boolean;
    procedure CollectTerms(ANode: Integer; ANegated, APatterns: Boolean; var ATerms: TArray<string>);
  public
    class function Parse(const AText: string): TLogQuery; static;
    { nothing to look for: everything matches }
    function IsEmpty: Boolean;
    { one word or phrase and nothing else }
    function IsPlain: Boolean;
    { ALowerText: the text in lower case }
    function Matches(const ALowerText: string): Boolean;
    { the words that must or may be there (not those under NOT), as typed but in lower case: what to mark }
    function Terms: TArray<string>;
    { the same of the regular expressions: their patterns }
    function Patterns: TArray<string>;
  end;

{ what marks AText in a line, as a regular expression: /…/ is one already, anything else is taken letter for letter.
  Upper and lower case alike }
function MarkPattern(const AText: string): string;

implementation

procedure TLogQuery.ReadTokens(const AText: string);

  procedure Put(AKind: Char; const AWord: string);
  begin
    var Token: TToken;
    Token.Kind := AKind;
    Token.Text := AWord;
    FTokens := FTokens + [Token];
  end;

var
  Count: Integer;
  PatternEnd: Integer;

  { a "/" later on that ends the word: PatternEnd. A path (/var/log) has none after its first }
  function SlashEnd(AStart: Integer): Boolean;
  begin
    PatternEnd := AStart + 1;
    while PatternEnd <= Count do
    begin
      if (AText[PatternEnd] = '/') and (PatternEnd > AStart + 1) and
        ((PatternEnd = Count) or (AText[PatternEnd + 1] <= ' ') or (AText[PatternEnd + 1] = ')')) then
        Exit(True);
      Inc(PatternEnd);
    end;
    Result := False;
  end;

  function RightPattern(const APattern: string): Boolean;
  begin
    try
      TRegEx.Create(APattern, [roIgnoreCase]).IsMatch('');
      Result := True;
    except
      Result := False;
    end;
  end;

begin
  FTokens := nil;
  var I := 1;
  Count := Length(AText);
  while I <= Count do
  begin
    var Letter := AText[I];
    if Letter <= ' ' then
      Inc(I)
    else if (Letter = '(') or (Letter = ')') or (Letter = '|') or (Letter = '&') or (Letter = '!') then
    begin
      Put(Letter, '');
      Inc(I);
    end
    else if (Letter = '/') and SlashEnd(I) then
    begin
      { /pattern/ }
      var Pattern := Copy(AText, I + 1, PatternEnd - I - 1);
      if RightPattern(Pattern) then
        Put('r', Pattern)
      else
        Put('w', LowerCase(Copy(AText, I, PatternEnd - I + 1)));
      I := PatternEnd + 1;
    end
    else if Letter = '"' then
    begin
      var QuoteEnd := Pos('"', AText, I + 1);
      if QuoteEnd = 0 then
        QuoteEnd := Count + 1;
      if QuoteEnd > I + 1 then
        Put('w', LowerCase(Copy(AText, I + 1, QuoteEnd - I - 1)));
      I := QuoteEnd + 1;
    end
    else
    begin
      var Start := I;
      while (I <= Count) and (AText[I] > ' ') and (AText[I] <> '(') and (AText[I] <> ')') and (AText[I] <> '|') and
        (AText[I] <> '&') and (AText[I] <> '"') do
        Inc(I);
      var Found := Copy(AText, Start, I - Start);

      if SameText(Found, 'and') then
        Put('&', '')
      else if SameText(Found, 'or') then
        Put('|', '')
      else if SameText(Found, 'not') then
        Put('!', '')
      else if (Length(Found) > 1) and (Found[1] = '-') then
      begin
        { -word: without it }
        Put('!', '');
        Put('w', LowerCase(Copy(Found, 2, MaxInt)));
      end
      else
        Put('w', LowerCase(Found));
    end;
  end;
end;

function TLogQuery.Add(AKind: TNodeKind; const ATerm: string; ALeft, ARight: Integer): Integer;
begin
  var Node: TNode;
  Node.Kind := AKind;
  Node.Term := ATerm;
  if AKind = nkRegex then
    Node.Regex := TRegEx.Create(ATerm, [roIgnoreCase]);
  Node.Left := ALeft;
  Node.Right := ARight;
  FNodes := FNodes + [Node];
  Result := High(FNodes);
end;

function TLogQuery.TokenKind: Char;
begin
  Result := if FPlace <= High(FTokens) then FTokens[FPlace].Kind else #0;
end;

function TLogQuery.ReadOr: Integer;
begin
  Result := ReadAnd;
  while TokenKind = '|' do
  begin
    Inc(FPlace);
    var Right := ReadAnd;
    if Result < 0 then
      Result := Right
    else if Right >= 0 then
      Result := Add(nkOr, '', Result, Right);
  end;
end;

function TLogQuery.ReadAnd: Integer;
begin
  Result := ReadNot;
  while True do
  begin
    var Kind := TokenKind;
    if Kind = '&' then
      Inc(FPlace)
    else if (Kind <> 'w') and (Kind <> 'r') and (Kind <> '!') and (Kind <> '(') then
      Break;

    var Right := ReadNot;
    if Result < 0 then
      Result := Right
    else if Right >= 0 then
      Result := Add(nkAnd, '', Result, Right);
  end;
end;

function TLogQuery.ReadNot: Integer;
begin
  Result := -1;
  case TokenKind of
    '!':
      begin
        Inc(FPlace);
        var Inner := ReadNot;
        if Inner >= 0 then
          Result := Add(nkNot, '', Inner, -1);
      end;
    '(':
      begin
        Inc(FPlace);
        Result := ReadOr;
        if TokenKind = ')' then
          Inc(FPlace);
      end;
    'w':
      begin
        Result := Add(nkTerm, FTokens[FPlace].Text, -1, -1);
        Inc(FPlace);
      end;
    'r':
      begin
        Result := Add(nkRegex, FTokens[FPlace].Text, -1, -1);
        Inc(FPlace);
      end;
  end;
end;

class function TLogQuery.Parse(const AText: string): TLogQuery;
begin
  Result := Default(TLogQuery);
  Result.FRoot := -1;
  Result.ReadTokens(AText);

  while Result.FPlace <= High(Result.FTokens) do
  begin
    var Before := Result.FPlace;
    var Part := Result.ReadOr;
    if Part >= 0 then
      Result.FRoot := if Result.FRoot < 0 then Part else Result.Add(nkAnd, '', Result.FRoot, Part);
    { a ")" with no "(", an operator with nothing after it: passed over }
    if Result.FPlace = Before then
      Inc(Result.FPlace);
  end;
  Result.FTokens := nil;
end;

function TLogQuery.IsEmpty: Boolean;
begin
  Result := (FNodes = nil) or (FRoot < 0);
end;

function TLogQuery.IsPlain: Boolean;
begin
  Result := (Length(FNodes) = 1) and (FRoot = 0) and (FNodes[0].Kind = nkTerm);
end;

function TLogQuery.NodeMatches(ANode: Integer; const ALowerText: string): Boolean;
begin
  case FNodes[ANode].Kind of
    nkTerm:
      Result := Pos(FNodes[ANode].Term, ALowerText) > 0;
    nkRegex:
      Result := FNodes[ANode].Regex.IsMatch(ALowerText);
    nkAnd:
      Result := NodeMatches(FNodes[ANode].Left, ALowerText) and NodeMatches(FNodes[ANode].Right, ALowerText);
    nkOr:
      Result := NodeMatches(FNodes[ANode].Left, ALowerText) or NodeMatches(FNodes[ANode].Right, ALowerText);
  else
    Result := not NodeMatches(FNodes[ANode].Left, ALowerText);
  end;
end;

function TLogQuery.Matches(const ALowerText: string): Boolean;
begin
  Result := IsEmpty or NodeMatches(FRoot, ALowerText);
end;

procedure TLogQuery.CollectTerms(ANode: Integer; ANegated, APatterns: Boolean; var ATerms: TArray<string>);
begin
  if ANode < 0 then
    Exit;
  case FNodes[ANode].Kind of
    nkTerm:
      if not ANegated and not APatterns then
        ATerms := ATerms + [FNodes[ANode].Term];
    nkRegex:
      if not ANegated and APatterns then
        ATerms := ATerms + [FNodes[ANode].Term];
    nkNot:
      CollectTerms(FNodes[ANode].Left, not ANegated, APatterns, ATerms);
  else
    begin
      CollectTerms(FNodes[ANode].Left, ANegated, APatterns, ATerms);
      CollectTerms(FNodes[ANode].Right, ANegated, APatterns, ATerms);
    end;
  end;
end;

function TLogQuery.Terms: TArray<string>;
begin
  Result := nil;
  if not IsEmpty then
    CollectTerms(FRoot, False, False, Result);
end;

function TLogQuery.Patterns: TArray<string>;
begin
  Result := nil;
  if not IsEmpty then
    CollectTerms(FRoot, False, True, Result);
end;

function MarkPattern(const AText: string): string;
const
  Special = '\.^$|?*+()[]{}';
begin
  var Typed := Trim(AText);
  if Typed = '' then
    Exit('');
  if (Length(Typed) > 2) and (Typed[1] = '/') and (Typed[Length(Typed)] = '/') then
    Exit('(?i)' + Copy(Typed, 2, Length(Typed) - 2));

  Result := '(?i)';
  for var I := 1 to Length(Typed) do
    Result := if Pos(Typed[I], Special) > 0 then Result + '\' + Typed[I] else Result + Typed[I];
end;

end.
