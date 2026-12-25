unit LogTitle;

{ What the main window has in its title bar }

interface

{$REGION 'uses'}
uses
  System.Classes,
  System.UITypes,
  Vcl.Controls,
  Vcl.Direct2D;
{$ENDREGION}

type
  { the buttons of the application in the title bar, on a ground of their own: a long caption ends before it }
  TTitleTools = class(TCustomControl)
  protected
    function PaintedBgColor: TColor; override;
    procedure DoPaintD2D(ACanvas: TD2DCanvas); override;
  end;

implementation

{$REGION 'uses'}
uses
  Winapi.Windows,
  Vcl.Base.Forms,
  Vcl.Style,
  Vcl.Themes;
{$ENDREGION}

function TTitleTools.PaintedBgColor: TColor;
begin
  Result := Theme('bg.secondary');
  if Parent is TTitleBar then
  begin
    { $RRGGBB }
    var Ground := TTitleBar(Parent).ComputedStyle.Background.Rgb;
    Result := TColor(RGB(Byte(Ground shr 16), Byte(Ground shr 8), Byte(Ground)));
  end;
end;

procedure TTitleTools.DoPaintD2D(ACanvas: TD2DCanvas);
begin
  D2D.Clear(PaintedBgColor);
end;

end.
