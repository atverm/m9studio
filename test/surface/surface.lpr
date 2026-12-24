program surface;

{ A trial for stage 2 of docs/ide-plan.md: can a form be drawn inside
  another window, with its controls dead?

  surface design   the controls are csDesigning; a TIDesigner gets their mouse
  surface live     the same without it, to show that the check can fail

  It clicks on each control, types in it, turns the wheel over it and drags
  it, with the events of the system and not the LCL's, and prints what each
  did.  The last line counts.  PICTURE=file.png keeps a picture. }

{$mode objfpc}{$H+}
{$IFDEF LCLcocoa}{$modeswitch objectivec1}{$ENDIF}
{$IFDEF WINDOWS}{$APPTYPE CONSOLE}{$ENDIF}

uses
  {$IFDEF UNIX} cthreads, {$ENDIF}
  {$IFDEF LCLcocoa} MacOSAll, CocoaAll, {$ENDIF}
  {$IFDEF WINDOWS} Windows, {$ENDIF}
  Interfaces, Classes, SysUtils, Types, LCLType, LCLIntf, LMessages, Graphics, Forms, Controls,
  {$IFDEF CODEEDIT} SynEdit, {$ENDIF}
  {$IFDEF LCLgtk2} Process, {$ENDIF}
  StdCtrls, ExtCtrls, ComCtrls, Spin, EditBtn, Grids;

type
  THack = class(TComponent);        { SetDesigning is protected }

  { what is on the form: its name, and that it did something }
  TThing = class
    Name: string;
    C: TControl;
    procedure Did(Sender: TObject);
    procedure DidCell(Sender: TObject; ACol, ARow: Integer);
    procedure DidUser(Sender: TObject; User: Boolean);
  end;

  TDesign = class(TIDesigner)
    function IsDesignMsg(Sender: TControl; var Message: TLMessage): Boolean; override;
    procedure UTF8KeyPress(var UTF8Key: TUTF8Char); override;
    procedure Modified; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure PaintGrid; override;
    procedure ValidateRename(AComponent: TComponent; const CurName, NewName: string); override;
    function GetShiftState: TShiftState; override;
    procedure SelectOnlyThisComponent(AComponent: TComponent); override;
    function UniqueName(const BaseName: string): string; override;
    procedure PrepareFreeDesigner(AFreeComponent: Boolean); override;
  end;

  { a handle or a side of the frame round what is selected; and what has
    the keyboard while one designs }
  TGrip = class(TCustomControl)
  public
    At: Integer;
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  end;

  THand = class(TThread)            { the user }
  public
    P: TPoint; Which: TThing; Grip: Integer;
    procedure Where;
    procedure WhereGrip;
    procedure Finish;
    procedure Picture;
    procedure Shot;
    procedure Mouse(What: Integer; X, Y: Integer);
    procedure Key(Ch: Char; Arrow: Boolean);
    procedure Execute; override;
  end;

const
  mMove = 0; mDown = 1; mUp = 2; mDrag = 3; mWheel = 4;
  Order: array[0..7] of TPoint = ((X:0;Y:0),(X:1;Y:0),(X:2;Y:0),(X:0;Y:1),(X:2;Y:1),(X:0;Y:2),(X:1;Y:2),(X:2;Y:2));

var
  Host, Sheet: TForm;
  Box: TScrollBox;
  Things: TList;
  Grips: array[0..11] of TGrip;     { 0..7 handles, 8..11 sides }
  Keys, Glass: TGrip;
  Selected: TThing;
  Held: Boolean; DragFrom: TPoint; DragRect: TRect; DragGrip: Integer = -1;
  Design: Boolean;
  Reacted, Picked, Moved, Sized, KeysSeen, Wrong: Integer;
  Quiet: Boolean = True;            { while the form is made }
  First: string;

procedure Say(const S: string);
begin
  WriteLn(S); Flush(Output);
end;

function StateOf(C: TControl): string;
var i: Integer;
begin
  Result := '';
  if C is TCustomEdit then Result := TCustomEdit(C).Text
  else if C is TCustomComboBox then Result := TCustomComboBox(C).Text + '/' + IntToStr(TCustomComboBox(C).ItemIndex)
  else if C is TCustomEditButton then Result := TCustomEditButton(C).Text
  else if C is TCustomListBox then Result := IntToStr(TCustomListBox(C).ItemIndex)
  else if C is TCheckBox then Result := BoolToStr(TCheckBox(C).Checked, True)
  else if C is TRadioButton then Result := BoolToStr(TRadioButton(C).Checked, True)
  else if C is TRadioGroup then Result := IntToStr(TRadioGroup(C).ItemIndex)
  else if C is TTrackBar then Result := IntToStr(TTrackBar(C).Position)
  else if C is TPageControl then Result := IntToStr(TPageControl(C).ActivePageIndex)
  else if C is TStringGrid then Result := Format('%d %d %s', [TStringGrid(C).Col, TStringGrid(C).Row, TStringGrid(C).Rows[1].CommaText])
  else if C is TTreeView then begin
    if TTreeView(C).Selected <> nil then Result := TTreeView(C).Selected.Text;
    for i := 0 to TTreeView(C).Items.Count - 1 do Result := Result + BoolToStr(TTreeView(C).Items[i].Expanded, '+', '-');
  end
  {$IFDEF CODEEDIT} else if C is TSynEdit then Result := TSynEdit(C).Text {$ENDIF};
end;

function States: string;
var i: Integer;
begin
  Result := '';
  for i := 0 to Things.Count - 1 do with TThing(Things[i]) do Result := Result + Name + '=' + StateOf(C) + LineEnding;
end;

procedure TThing.Did(Sender: TObject);
begin
  if Quiet then Exit;
  Inc(Reacted); Say('  REACTED ' + Name);
end;
procedure TThing.DidCell(Sender: TObject; ACol, ARow: Integer); begin Did(Sender) end;
procedure TThing.DidUser(Sender: TObject; User: Boolean); begin Did(Sender) end;

{ ---- the frame ---- }

function RectOf(C: TControl): TRect;      { on the sheet }
begin
  Result.TopLeft := Sheet.ScreenToClient(C.Parent.ClientToScreen(Point(C.Left, C.Top)));
  Result.BottomRight := Point(Result.Left + C.Width, Result.Top + C.Height);
end;

procedure Frame(const R: TRect);
const S = 7;
var i, W, H: Integer;
begin
  W := R.Right - R.Left; H := R.Bottom - R.Top;
  Grips[8].SetBounds(R.Left - 1, R.Top - 1, W + 2, 1);
  Grips[9].SetBounds(R.Left - 1, R.Bottom, W + 2, 1);
  Grips[10].SetBounds(R.Left - 1, R.Top, 1, H);
  Grips[11].SetBounds(R.Right, R.Top, 1, H);
  for i := 0 to 7 do
    Grips[i].SetBounds(R.Left + W * Order[i].X div 2 - S div 2, R.Top + H * Order[i].Y div 2 - S div 2, S, S);
  for i := 11 downto 0 do begin Grips[i].Visible := True; Grips[i].BringToFront end;
end;

procedure Choose(T: TThing);
begin
  Selected := T;
  if Keys.CanFocus then Keys.SetFocus;
  Frame(RectOf(T.C));
end;

{ what is at a place of the screen: the deepest, and of two beside each
  other the one in front.  Not the message's Sender, for a label has no
  window and its parent is told. }
function Hit(S: TPoint): TThing;
var i: Integer; T: TThing; P: TPoint; D, Best: Integer; C: TControl;
begin
  Result := nil; Best := -1;
  for i := 0 to Things.Count - 1 do begin
    T := TThing(Things[i]);
    if not T.C.IsVisible then Continue;
    P := T.C.Parent.ScreenToClient(S);
    if not PtInRect(T.C.BoundsRect, P) then Continue;
    D := 0; C := T.C; while C <> Sheet do begin Inc(D); C := C.Parent end;
    if D >= Best then begin Best := D; Result := T end;
  end;
end;

procedure DragTo(S: TPoint);
var R: TRect; D: TPoint; O: TPoint;
begin
  D := Point(S.X - DragFrom.X, S.Y - DragFrom.Y); R := DragRect;
  if DragGrip < 0 then OffsetRect(R, D.X, D.Y)
  else begin
    O := Order[DragGrip];
    if O.X = 0 then Inc(R.Left, D.X) else if O.X = 2 then Inc(R.Right, D.X);
    if O.Y = 0 then Inc(R.Top, D.Y) else if O.Y = 2 then Inc(R.Bottom, D.Y);
  end;
  Frame(R);
end;

procedure DragEnd(S: TPoint);
var D, O: TPoint; C: TControl; L, T, W, H: Integer;
begin
  Held := False;
  D := Point(S.X - DragFrom.X, S.Y - DragFrom.Y);
  if (D.X = 0) and (D.Y = 0) then Exit;
  C := Selected.C; L := C.Left; T := C.Top; W := C.Width; H := C.Height;
  if DragGrip < 0 then begin
    C.SetBounds(L + D.X, T + D.Y, W, H); Inc(Moved);
    Say(Format('  moved %s by %d,%d', [Selected.Name, C.Left - L, C.Top - T]));
  end else begin
    O := Order[DragGrip];
    if O.X = 2 then Inc(W, D.X); if O.Y = 2 then Inc(H, D.Y);
    C.SetBounds(L, T, W, H); Inc(Sized);
    Say(Format('  sized %s by handle %d', [Selected.Name, DragGrip]));
  end;
  Frame(RectOf(C));
end;

{ ---- the designer ---- }

function TDesign.IsDesignMsg(Sender: TControl; var Message: TLMessage): Boolean;
var S: TPoint; T: TThing;
begin
  Result := False;
  case Message.Msg of
    LM_KEYFIRST..LM_KEYLAST, LM_CONTEXTMENU: Result := True;
    LM_MOUSEWHEEL: begin Result := True; Message.Result := 1 end;   { heard: the control must not }
    LM_NCHITTEST:                       { Windows: the mouse is for what is behind, the sheet }
      if Sender <> Sheet then begin Result := True; Message.Result := -1 end;
    LM_LBUTTONDOWN, LM_LBUTTONDBLCLK, LM_LBUTTONUP, LM_MOUSEMOVE:
      begin
        Result := True;
        S := Sender.ClientToScreen(SmallPointToPoint(TLMMouse(Message).Pos));
        case Message.Msg of
          LM_LBUTTONDOWN, LM_LBUTTONDBLCLK:
            begin
              T := Hit(S);
              if T = nil then begin Say('  nothing there'); Exit end;
              Inc(Picked); Say('  picked ' + T.Name);
              Choose(T);
              Held := True; DragFrom := S; DragGrip := -1; DragRect := RectOf(T.C);
            end;
          LM_MOUSEMOVE: if Held then DragTo(S);
          LM_LBUTTONUP: if Held then DragEnd(S);
        end;
      end;
    LM_RBUTTONDOWN, LM_RBUTTONUP, LM_RBUTTONDBLCLK, LM_MBUTTONDOWN, LM_MBUTTONUP: Result := True;
  end;
end;

procedure TDesign.UTF8KeyPress(var UTF8Key: TUTF8Char); begin UTF8Key := '' end;
procedure TDesign.Modified; begin end;
procedure TDesign.Notification(AComponent: TComponent; Operation: TOperation); begin end;
procedure TDesign.PaintGrid;
var X, Y: Integer;
begin
  Sheet.Canvas.Pen.Color := clGray;
  for Y := 0 to Sheet.Height div 8 do for X := 0 to Sheet.Width div 8 do Sheet.Canvas.Pixels[X * 8, Y * 8] := clSilver;
end;
procedure TDesign.ValidateRename(AComponent: TComponent; const CurName, NewName: string); begin end;
function TDesign.GetShiftState: TShiftState; begin Result := [] end;
procedure TDesign.SelectOnlyThisComponent(AComponent: TComponent); begin end;
function TDesign.UniqueName(const BaseName: string): string; begin Result := BaseName end;
procedure TDesign.PrepareFreeDesigner(AFreeComponent: Boolean); begin end;

procedure TGrip.Paint;
begin
  if At < 0 then Exit;
  Canvas.Brush.Color := TColor($D06020); Canvas.FillRect(ClientRect);
end;
procedure Press(S: TPoint);
var T: TThing;
begin
  T := Hit(S);
  if T = nil then begin Say('  nothing there'); Exit end;
  Inc(Picked); Say('  picked ' + T.Name);
  Choose(T);
  Held := True; DragFrom := S; DragGrip := -1; DragRect := RectOf(T.C);
end;
procedure TGrip.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if At = -2 then begin Press(ClientToScreen(Point(X, Y))); Exit end;
  if (At < 0) or (At > 7) then Exit;
  Held := True; DragGrip := At; DragFrom := ClientToScreen(Point(X, Y)); DragRect := RectOf(Selected.C);
end;
procedure TGrip.MouseMove(Shift: TShiftState; X, Y: Integer);
begin if Held and ((DragGrip = At) or (At = -2)) then DragTo(ClientToScreen(Point(X, Y))) end;
procedure TGrip.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin if Held and ((DragGrip = At) or (At = -2)) then DragEnd(ClientToScreen(Point(X, Y))) end;
procedure TGrip.KeyDown(var Key: Word; Shift: TShiftState);
begin
  Inc(KeysSeen); Key := 0;
end;

{ ---- the user ---- }

procedure THand.Where;
begin P := Which.C.ClientToScreen(Point(Which.C.Width div 2, Which.C.Height div 2)) end;
procedure THand.WhereGrip;
begin P := Grips[Grip].ClientToScreen(Point(3, 3)) end;

procedure THand.Mouse(What: Integer; X, Y: Integer);
{$IFDEF LCLcocoa}
var Pool: NSAutoreleasePool; E: NSEvent; W: NSWindow; Q: NSPoint; K: NSEventType; CG: CGEventRef;
begin
  Pool := NSAutoreleasePool.alloc.init;
  W := NSView(Host.Handle).window;
  Q.x := X; Q.y := NSScreen(NSScreen.screens.objectAtIndex(0)).frame.size.height - Y;
  Q := W.convertScreenToBase(Q);
  if What = mWheel then begin
    CG := CGEventCreateScrollWheelEvent(nil, kCGScrollEventUnitLine, 1, -3);
    CGEventSetLocation(CG, CGPointMake(X, Y));
    E := NSEvent.eventWithCGEvent(CG);
  end else begin
    case What of
      mDown: K := NSLeftMouseDown; mUp: K := NSLeftMouseUp; mDrag: K := NSLeftMouseDragged;
    else K := NSMouseMoved end;
    E := NSEvent.mouseEventWithType_location_modifierFlags_timestamp_windowNumber_context_eventNumber_clickCount_pressure(
      K, Q, 0, NSProcessInfo.processInfo.systemUptime, W.windowNumber, nil, 0, 1, 1);
  end;
  NSApp.postEvent_atStart(E, False);
  Pool.release;
{$ENDIF}
{$IFDEF WINDOWS}
var I: TInput;
begin
  FillChar(I, SizeOf(I), 0); I._Type := INPUT_MOUSE;
  case What of
    mDown: I.mi.dwFlags := MOUSEEVENTF_LEFTDOWN;
    mUp: I.mi.dwFlags := MOUSEEVENTF_LEFTUP;
    mWheel: begin I.mi.dwFlags := MOUSEEVENTF_WHEEL; I.mi.mouseData := DWORD(-120) end;
  else
    SetCursorPos(X, Y); Sleep(30); Exit
  end;
  SendInput(1, @I, SizeOf(I));
{$ENDIF}
{$IFDEF LCLgtk2}
var O: string;
begin
  case What of
    mDown: RunCommand('xdotool', ['mousedown', '1'], O);
    mUp: RunCommand('xdotool', ['mouseup', '1'], O);
    mWheel: RunCommand('xdotool', ['click', '5'], O);
  else RunCommand('xdotool', ['mousemove', IntToStr(X), IntToStr(Y)], O) end;
{$ENDIF}
  Sleep(40);
end;

procedure THand.Key(Ch: Char; Arrow: Boolean);
{$IFDEF LCLcocoa}
var Pool: NSAutoreleasePool; W: NSWindow; S: NSString; Code: Integer; i: Integer; E: NSEvent;
const K: array[0..1] of NSEventType = (NSKeyDown, NSKeyUp);
begin
  Pool := NSAutoreleasePool.alloc.init;
  W := NSView(Host.Handle).window;
  if Arrow then begin Code := 124; S := NSString.stringWithUTF8String(#$EF#$9C#$83) end
  else begin Code := 7; S := NSString.stringWithUTF8String(PChar(string(Ch))) end;
  for i := 0 to 1 do begin
    E := NSEvent.keyEventWithType_location_modifierFlags_timestamp_windowNumber_context_characters_charactersIgnoringModifiers_isARepeat_keyCode(
      K[i], NSMakePoint(0, 0), 0, NSProcessInfo.processInfo.systemUptime, W.windowNumber, nil, S, S, False, Code);
    NSApp.postEvent_atStart(E, False);
  end;
  Pool.release;
{$ENDIF}
{$IFDEF WINDOWS}
var I: TInput; j: Integer;
begin
  for j := 0 to 1 do begin
    FillChar(I, SizeOf(I), 0); I._Type := INPUT_KEYBOARD;
    if Arrow then I.ki.wVk := VK_RIGHT else I.ki.wVk := Ord(UpCase(Ch));
    if j = 1 then I.ki.dwFlags := KEYEVENTF_KEYUP;
    SendInput(1, @I, SizeOf(I));
  end;
{$ENDIF}
{$IFDEF LCLgtk2}
var O: string;
begin
  if Arrow then RunCommand('xdotool', ['key', 'Right'], O) else RunCommand('xdotool', ['key', Ch], O);
{$ENDIF}
  Sleep(40);
end;

procedure THand.Picture;
var F: string;
{$IFDEF LCLcocoa}
  V: NSView; R: NSBitmapImageRep;
begin
  F := SysUtils.GetEnvironmentVariable('PICTURE'); if F = '' then Exit;
  V := NSView(Host.Handle).window.contentView;
  R := V.bitmapImageRepForCachingDisplayInRect(V.bounds);
  V.cacheDisplayInRect_toBitmapImageRep(V.bounds, R);
  R.representationUsingType_properties(NSPNGFileType, nil).writeToFile_atomically(NSString.stringWithUTF8String(PChar(F)), True);
{$ELSE}
  B: TBitmap; G: TPortableNetworkGraphic; DC: HDC;
begin
  F := SysUtils.GetEnvironmentVariable('PICTURE'); if F = '' then Exit;
  B := TBitmap.Create; G := TPortableNetworkGraphic.Create; DC := LCLIntf.GetDC(0);
  B.LoadFromDevice(DC); LCLIntf.ReleaseDC(0, DC);
  G.Assign(B); G.SaveToFile(F); G.Free; B.Free;
{$ENDIF}
end;

procedure THand.Shot; begin Synchronize(@Picture) end;

procedure THand.Finish;
var Now_: string; A, B: TStringList; i: Integer;
begin
  Now_ := States;
  A := TStringList.Create; B := TStringList.Create; A.Text := First; B.Text := Now_;
  for i := 0 to A.Count - 1 do
    if (i < B.Count) and (A[i] <> B[i]) then begin Inc(Wrong); Say('  CHANGED ' + A[i] + ' -> ' + B[i]) end;
  Say(Format('%s: %d controls, %d picked, %d moved, %d sized, %d keys to the designer; %d reactions, %d changed',
    [ParamStr(1), Things.Count, Picked, Moved, Sized, KeysSeen, Reacted, Wrong]));
  Application.Terminate;
end;

procedure THand.Execute;
var i, j: Integer;
begin
  Sleep(1500);
  for i := 0 to Things.Count - 1 do begin
    Which := TThing(Things[i]);
    if Which.Name = 'Page2' then Continue;
    Say(Which.Name);
    Synchronize(@Where);
    Mouse(mMove, P.X, P.Y); Mouse(mDown, P.X, P.Y); Mouse(mUp, P.X, P.Y);
    Key('x', False); Key(' ', True);
    Mouse(mWheel, P.X, P.Y);
    { and a drag }
    Mouse(mMove, P.X, P.Y); Mouse(mDown, P.X, P.Y);
    for j := 1 to 4 do Mouse(mDrag, P.X + 2 * j, P.Y + j);
    Mouse(mUp, P.X + 8, P.Y + 4);
    Sleep(150);
    if Design and (i mod 5 = 0) then begin
      Grip := 7; Synchronize(@WhereGrip);
      Mouse(mMove, P.X, P.Y); Mouse(mDown, P.X, P.Y);
      Mouse(mDrag, P.X + 3, P.Y + 2); Mouse(mDrag, P.X + 6, P.Y + 4); Mouse(mUp, P.X + 6, P.Y + 4);
      Sleep(100);
    end;
  end;
  Sleep(300); Shot;
  Synchronize(@Finish);
end;

{ ---- the form ---- }

function Add(const Name: string; C: TControl; P: TWinControl; X, Y, W, H: Integer): TThing;
begin
  Result := TThing.Create; Result.Name := Name; Result.C := C;
  C.AutoSize := False;
  if P <> nil then begin C.SetBounds(X, Y, W, H); C.Parent := P end;
  Things.Add(Result);
end;

procedure Fill;
var F: TForm; T: TThing; P: TWinControl; Pages: TPageControl; Sh: TTabSheet; N: TTreeNode; G: TStringGrid; B: TToolButton; i: Integer;
begin
  F := Sheet;
  T := Add('Label', TLabel.Create(F), F, 10, 10, 90, 20); TLabel(T.C).Caption := 'A label'; TLabel(T.C).OnClick := @T.Did;
  T := Add('Edit', TEdit.Create(F), F, 110, 8, 100, 26); TEdit(T.C).Text := 'edit'; TEdit(T.C).OnChange := @T.Did; TEdit(T.C).OnEnter := @T.Did;
  T := Add('Button', TButton.Create(F), F, 230, 8, 90, 28); TButton(T.C).Caption := 'Button'; TButton(T.C).OnClick := @T.Did;
  T := Add('Check', TCheckBox.Create(F), F, 340, 10, 100, 24); TCheckBox(T.C).Caption := 'Check'; TCheckBox(T.C).OnChange := @T.Did;
  T := Add('Radio', TRadioButton.Create(F), F, 460, 10, 100, 24); TRadioButton(T.C).Caption := 'Radio'; TRadioButton(T.C).OnChange := @T.Did;
  T := Add('Memo', TMemo.Create(F), F, 10, 50, 150, 70); TMemo(T.C).Text := 'memo'; TMemo(T.C).OnChange := @T.Did; TMemo(T.C).OnEnter := @T.Did;
  T := Add('List', TListBox.Create(F), F, 180, 50, 110, 70); TListBox(T.C).Items.CommaText := 'one,two,three,four'; TListBox(T.C).OnClick := @T.Did; TListBox(T.C).OnSelectionChange := @T.DidUser;
  T := Add('Combo', TComboBox.Create(F), F, 310, 50, 110, 28); TComboBox(T.C).Items.CommaText := 'one,two,three'; TComboBox(T.C).ItemIndex := 0; TComboBox(T.C).OnChange := @T.Did; TComboBox(T.C).OnDropDown := @T.Did;
  T := Add('Spin', TSpinEdit.Create(F), F, 440, 50, 80, 28); TSpinEdit(T.C).Value := 5; TSpinEdit(T.C).OnChange := @T.Did;
  T := Add('Date', TDateEdit.Create(F), F, 310, 90, 120, 28); TDateEdit(T.C).Text := '2026-12-25'; TDateEdit(T.C).OnChange := @T.Did;
  T := Add('Track', TTrackBar.Create(F), F, 440, 90, 130, 34); TTrackBar(T.C).Position := 3; TTrackBar(T.C).OnChange := @T.Did;
  T := Add('Progress', TProgressBar.Create(F), F, 10, 140, 150, 18); TProgressBar(T.C).Position := 40;
  T := Add('Paint', TPaintBox.Create(F), F, 180, 135, 60, 40); TPaintBox(T.C).OnClick := @T.Did;
  T := Add('Group', TRadioGroup.Create(F), F, 260, 135, 130, 90); TRadioGroup(T.C).Caption := 'Group'; TRadioGroup(T.C).Items.CommaText := 'one,two,three'; TRadioGroup(T.C).OnClick := @T.Did;
  T := Add('Panel', TPanel.Create(F), F, 410, 140, 170, 85); P := TPanel(T.C); TPanel(T.C).OnClick := @T.Did;
  T := Add('Inner', TButton.Create(F), P, 40, 25, 90, 28); TButton(T.C).Caption := 'in a panel'; TButton(T.C).OnClick := @T.Did;
  T := Add('Pages', TPageControl.Create(F), F, 10, 180, 230, 120); Pages := TPageControl(T.C);
  for i := 1 to 2 do begin
    Sh := TTabSheet.Create(F); Sh.PageControl := Pages; Sh.Caption := 'Page ' + IntToStr(i);
    if i = 1 then begin T := Add('InTab', TEdit.Create(F), Sh, 10, 10, 90, 26); TEdit(T.C).Text := 'tab'; TEdit(T.C).OnChange := @T.Did; TEdit(T.C).OnEnter := @T.Did end;
  end;
  Pages.ActivePageIndex := 0; Pages.OnChange := @TThing(Things[Things.Count - 2]).Did;
  T := Add('Grid', TStringGrid.Create(F), F, 260, 240, 190, 90); G := TStringGrid(T.C); G.ColCount := 3; G.RowCount := 4; G.Options := G.Options + [goEditing]; G.OnSelection := @T.DidCell;
  T := Add('Tree', TTreeView.Create(F), F, 465, 240, 115, 90); N := TTreeView(T.C).Items.Add(nil, 'root'); TTreeView(T.C).Items.AddChild(N, 'child'); TTreeView(T.C).Items.Add(nil, 'second'); TTreeView(T.C).OnSelectionChanged := @T.Did;
  T := Add('Bar', TToolBar.Create(F), F, 10, 315, 230, 30); T.C.Align := alNone; TToolBar(T.C).ShowCaptions := True;
  for i := 1 to 2 do begin B := TToolButton.Create(F); B.Caption := 'Tool ' + IntToStr(i); B.Parent := TToolBar(T.C); B.OnClick := @T.Did end;
  T := Add('Status', TStatusBar.Create(F), F, 10, 360, 230, 22); T.C.Align := alNone; TStatusBar(T.C).SimplePanel := True; TStatusBar(T.C).SimpleText := 'status'; T.C.SetBounds(10, 360, 230, 22);
  T := Add('Scroll', TScrollBox.Create(F), F, 260, 345, 190, 60);
  {$IFDEF CODEEDIT}
  T := Add('Code', TSynEdit.Create(F), F, 465, 345, 115, 70); TSynEdit(T.C).Text := 'MODULE A ;'; TSynEdit(T.C).OnChange := @T.Did; TSynEdit(T.C).OnEnter := @T.Did;
  {$ENDIF}
end;

var i: Integer;
begin
  Design := ParamStr(1) = 'design';
  if not Design and (ParamStr(1) <> 'live') then begin Say('surface design|live'); Halt(2) end;
  Application.Initialize;
  Application.CreateForm(TForm, Host);
  Host.Caption := 'M9 surface trial'; Host.SetBounds(60, 60, 700, 500);
  Keys := TGrip.Create(Host); Keys.At := -1; Keys.SetBounds(0, 0, 1, 1); Keys.TabStop := True; Keys.Parent := Host;
  Box := TScrollBox.Create(Host); Box.Align := alClient; Box.BorderSpacing.Left := 30; Box.BorderSpacing.Top := 20; Box.Parent := Host;
  Things := TList.Create;
  Sheet := TForm.CreateNew(nil);
  if Design then begin
    THack(TComponent(Sheet)).SetDesigning(True);
    Sheet.Designer := TDesign.Create;
  end;
  Sheet.BorderStyle := bsNone;
  Fill;
  {$IFDEF LCLcocoa}
  if Design then begin                { the glass: only Cocoa's views are clear }
    Glass := TGrip.Create(Host); Glass.At := -2; Glass.SetBounds(0, 0, 2000, 2000); Glass.Parent := Sheet;
  end;
  {$ENDIF}
  for i := 0 to 11 do begin
    Grips[i] := TGrip.Create(Host); Grips[i].At := i; Grips[i].Visible := False; Grips[i].Parent := Sheet;
  end;
  Sheet.SetBounds(10, 10, 600, 430);
  Sheet.Parent := Box; Sheet.Visible := True;
  Host.Show;
  First := States; Quiet := False;
  THand.Create(False);
  Application.Run;
end.
