unit LogLang;

{ The languages of the viewer. The texts in the source and in the form files are Korean, and a text is its own key:
  lang\en.txt has a line for each, 'Korean<tab>translation', with \n for a line break. What is not in it stays
  Korean. The build does not notice a change of that file alone: this unit has to be saved again. }

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.Generics.Collections;
{$ENDREGION}

type
  TFormText = record
    { as in the form file }
    Korean: string;
    { as it was put there }
    Shown: string;
  end;

  { the texts of a form that stays open while the language changes. What the program itself wrote in the meantime
    is left alone }
  TFormTexts = class
  private
    FForm: TComponent;
    { by the object, its property and the line }
    FTexts: TDictionary<string, TFormText>;
    FRead: Boolean;
    function TextFor(AObject: TObject; const AName, AText: string): string;
  public
    { AForm was just read }
    constructor Create(AForm: TComponent);
    destructor Destroy; override;
    { the first time, and after each change of the language }
    procedure Translate;
  end;

{ the text in the language of the viewer }
function Tr(const AText: string): string; overload;
{ the same, with Format }
function Tr(const AText: string; const AArgs: array of const): string; overload;
{ 'ko' or 'en'. ACode '' is the language of Windows: Korean, or else English }
procedure UseLanguage(const ACode: string);
{ a form that was just read, and all in it: once }
procedure TranslateForm(AForm: TComponent);

implementation

{$REGION 'uses'}
uses
  System.SysUtils,
  System.TypInfo,
  System.Lang;
{$ENDREGION}

{$embedstr EnglishTexts 'lang\en.txt'}

var
  { nil: Korean }
  GTexts: TDictionary<string, string>;
  { read when it is first used }
  GEnglish: TDictionary<string, string>;

function Tr(const AText: string): string;
begin
  var Texts := GTexts;
  if (Texts = nil) or not Texts.TryGetValue(AText, Result) then
    Result := AText;
end;

function Tr(const AText: string; const AArgs: array of const): string;
begin
  Result := Format(Tr(AText), AArgs);
end;

function ReadTexts(const AEmbedded: string): TDictionary<string, string>;
begin
  { a character of the constant is a byte of the file }
  var Bytes: TBytes;
  SetLength(Bytes, Length(AEmbedded));
  for var I := 0 to High(Bytes) do
    Bytes[I] := Byte(Ord(AEmbedded[I + 1]));

  Result := TDictionary<string, string>.Create;
  for var Line in TEncoding.UTF8.GetString(Bytes).Replace(#13, '').Split([#10]) do
  begin
    var Tab := Pos(#9, Line);
    if Tab > 1 then
      Result.AddOrSetValue(Copy(Line, 1, Tab - 1).Replace('\n', #13#10), Copy(Line, Tab + 1).Replace('\n', #13#10));
  end;
end;

procedure UseLanguage(const ACode: string);
begin
  var Code := ResolveLanguage(ACode);
  if Code <> 'ko' then
    Code := 'en';
  if (Code = 'ko') = (GTexts = nil) then
    Exit;

  if GEnglish = nil then
    GEnglish := ReadTexts(EnglishTexts);
  GTexts := if Code = 'ko' then nil else GEnglish;
  { the dialogs and menus of the platform }
  ChangeLanguage(Code);
end;

{ ATexts nil: only this once }
procedure TranslateObject(AObject: TObject; ATexts: TFormTexts);

  function TextFor(const AName, AText: string): string;
  begin
    Result := if ATexts = nil then Tr(AText) else ATexts.TextFor(AObject, AName, AText);
  end;

begin
  if AObject is TStrings then
  begin
    var Lines := TStrings(AObject);
    for var I := 0 to Lines.Count - 1 do
    begin
      var Text := TextFor(IntToStr(I), Lines[I]);
      if Text <> Lines[I] then
        Lines[I] := Text;
    end;
    Exit;
  end;
  if AObject is TCollection then
    for var Item in TCollection(AObject) do
      TranslateObject(Item, ATexts);

  var List: PPropList;
  var Count := GetPropList(AObject.ClassInfo, List);
  if Count = 0 then
    Exit;
  try
    for var I := 0 to Count - 1 do
    begin
      var Info := List^[I];
      if Info^.GetProc = nil then
        Continue;
      case Info^.PropType^.Kind of
        tkUString, tkLString, tkWString, tkString, tkAString:
          if Info^.SetProc <> nil then
          begin
            var Text := GetStrProp(AObject, Info);
            var Wanted := TextFor(string(Info^.Name), Text);
            if Wanted <> Text then
              SetStrProp(AObject, Info, Wanted);
          end;
        tkClass:
          begin
            var Value := GetObjectProp(AObject, Info);
            { a component is reached as one of the form }
            if (Value is TStrings) or (Value is TCollection) then
              TranslateObject(Value, ATexts);
          end;
      end;
    end;
  finally
    FreeMem(List);
  end;
end;

procedure TranslateAll(AForm: TComponent; ATexts: TFormTexts);
begin
  TranslateObject(AForm, ATexts);
  for var I := 0 to AForm.ComponentCount - 1 do
    TranslateObject(AForm.Components[I], ATexts);
end;

procedure TranslateForm(AForm: TComponent);
begin
  TranslateAll(AForm, nil);
end;

{ TFormTexts }

constructor TFormTexts.Create(AForm: TComponent);
begin
  inherited Create;
  FForm := AForm;
  FTexts := TDictionary<string, TFormText>.Create;
end;

destructor TFormTexts.Destroy;
begin
  FTexts.Free;
  inherited;
end;

procedure TFormTexts.Translate;
begin
  TranslateAll(FForm, Self);
  FRead := True;
end;

function TFormTexts.TextFor(AObject: TObject; const AName, AText: string): string;

  function IsKorean: Boolean;
  begin
    for var Letter in AText do
      if Ord(Letter) >= $1100 then
        Exit(True);
    Result := False;
  end;

begin
  Result := AText;
  if AText = '' then
    Exit;

  var Key := IntToHex(NativeUInt(AObject)) + '.' + AName;
  var Known: TFormText;
  if FRead then
  begin
    if not FTexts.TryGetValue(Key, Known) or (Known.Shown <> AText) then
      Exit;
  end
  else if IsKorean then
    Known.Korean := AText
  else
    Exit;

  Known.Shown := Tr(Known.Korean);
  FTexts.AddOrSetValue(Key, Known);
  Result := Known.Shown;
end;

initialization

finalization
  GTexts := nil;
  FreeAndNil(GEnglish);

end.
