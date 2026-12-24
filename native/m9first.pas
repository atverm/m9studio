unit m9first;

{ With GTK 2 there is no widget set until m9gui_open, for making one ends
  the process when there is no display.  SynEdit looks for a font as the
  library loads, and asks the widget set.  This one has no display and no
  fonts, and stands in until then: so this unit is used before SynEdit. }

{$mode objfpc}{$H+}

interface

uses
  InterfaceBase, Classes, LCLType, LCLPlatformDef;

type
  TNoWidgets = class(TWidgetSet)
  public
    function LCLPlatform: TLCLPlatform; override;
    function EnumFontFamiliesEx(DC: HDC; lpLogFont: PLogFont; Callback: FontEnumExProc; Lparam: LParam; Flags: DWord): LongInt; override;
  end;

implementation

function TNoWidgets.LCLPlatform: TLCLPlatform;
begin
  Result := lpNoGUI;
end;

function TNoWidgets.EnumFontFamiliesEx(DC: HDC; lpLogFont: PLogFont; Callback: FontEnumExProc; Lparam: LParam; Flags: DWord): LongInt;
begin
  Result := 0;
end;

initialization
  WidgetSet := TNoWidgets.Create;
end.
