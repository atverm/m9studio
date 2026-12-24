library m9gui;

{ m9gui is Gui's window on the desktop: the LCL behind plain C names.

  A control is its index in a list, and text is UTF-8 octets with a
  length, so nothing of Pascal's crosses.  Nothing here calls into M9:
  an LCL event is queued, and m9gui_next answers the queue.  No Pascal
  exception leaves either; every entry catches, says so on stderr, and
  answers -1.

  Build: build-native.sh. }

{$mode objfpc}{$H+}
{$IFDEF LCLcocoa}{$modeswitch objectivec1}{$ENDIF}

uses
  {$IFDEF LCLcocoa} CocoaAll, {$ENDIF}
  {$IFDEF LCLgtk2} xlib, gtk2, Gtk2Int, {$ELSE} Interfaces, {$ENDIF}
  InterfaceBase, WSForms, Classes, SysUtils, Math, LCLType, LCLPlatformDef, LCLProc, LazFileUtils, Graphics, Forms, Controls, StdCtrls,
  ExtCtrls, ComCtrls, Spin, EditBtn, Grids, Menus, ActnList, Dialogs;

type
  { Gui.Kind, Gui.Prop and Gui.Event, in their order: test/names.sh holds
    the four lists to each other }
  TKind = (kWindow, kLabel, kEdit, kButton, kPanel, kMemo, kCheckBox, kRadioButton, kRadioGroup,
    kComboBox, kListBox, kSpinEdit, kDateEdit, kProgressBar, kTrackBar, kImage, kGroupBox,
    kScrollBox, kPageControl, kTabSheet, kSplitter, kStringGrid, kTreeView, kPaintBox,
    kMainMenu, kPopupMenu, kMenuItem, kActionList, kAction, kTimer, kOpenDialog, kSaveDialog, kChart);

  TProp = (pText, pColor, pFontColor, pFontHeight, pFontStyle, pEnabled, pVisible, pHint, pPopupMenu,
    pAlignment, pVerticalAlign, pWordWrap, pAutoSize, pReadOnly, pMaxLength, pTextHint, pEchoMode,
    pDefault, pCancel, pAction, pBevelOuter, pChecked, pItems, pItemIndex, pColumns, pComboStyle,
    pMinValue, pMaxValue, pValue, pIncrement, pPicture, pStretch, pProportional, pCenter, pActivePage,
    pColCount, pRowCount, pFixedCols, pFixedRows, pDefaultColWidth, pTitles, pEditing, pRow, pCol,
    pShortCut, pInterval, pTitle, pFilter, pDefaultExt, pChartStyle, pBottomTitle, pLeftTitle,
    pModalResult);

  TNews = (eClick, eDblClick, eChange, eEditingDone, eSelection, eEnter, eExit, eMouseDown, eMouseMove,
    eMouseUp, ePaint, eTimer, eAccept, eResize, eClosed, eShow, eReturn);

const
  EvResized = 100;      { Gui's own }
  EvMoved = 101;
  PCell = 100;          { Gui's own properties }
  PWidth = 101;
  PContent = 102;
  PRun = 103;
  PWantW = 104;
  PWantH = 105;
  PMoved = 106;
  PMouseX = 107;
  PMouseY = 108;
  PMouseButton = 109;
  NoValue = Low(LongInt);
  DAsk = 0; DPen = 1; DBrush = 2; DLine = 3; DBox = 4; DEllipse = 5; DText = 6;
  DClear = 7; DShow = 8;
  WShow = 1; WModal = 2; WClose = 3;

type
  TEvent = record
    Control, Event: LongInt;
    X, Y, Button: LongInt;       { of a mouse event; X is how far, of Moved }
  end;

  TItem = class
    Kind: TKind;
    C: TComponent;
    Id: LongInt;
    Win: TItem;                  { the window it stands in; a window's is itself }
    Title: string;               { of a window: macOS takes an & out of the one it shows }
    Wide, High: Integer;         { of a window: its inside, as Gui last heard of it }
    Modal, Seen: Boolean;        { of a window: it is, and it was shown before }
    Disabled: TList;             { of a modal one: the windows that wait }
    Picture: TBitmap;            { of a PaintBox: what was drawn }
    Grab: Integer;               { of a Splitter: where the mouse has it }
    Across: Boolean;
    Last: Integer;               { of a SpinEdit: the value it told last }
    Touched: Boolean;            { of a grid: a cell was typed in }
    function Control: TControl;
    procedure Click(Sender: TObject);
    procedure DblClick(Sender: TObject);
    procedure Change(Sender: TObject);
    procedure Toggle(Sender: TObject);
    procedure Touch(Sender: TObject; ACol, ARow: Integer; const Value: string);
    procedure EditingDone(Sender: TObject);
    procedure Select(Sender: TObject);
    procedure SelectionChange(Sender: TObject; User: Boolean);
    procedure SelectCell(Sender: TObject; ACol, ARow: Integer);
    procedure Enter(Sender: TObject);
    procedure Leave(Sender: TObject);
    procedure Down(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure Move(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure Up(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure Drag(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure DragUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure Dragged;
    procedure DragDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure Paint(Sender: TObject);
    procedure Tick(Sender: TObject);
    procedure Resize(Sender: TObject);
    procedure Close(Sender: TObject; var Action: TCloseAction);
  end;

  { what the LCL has for every control and publishes for some }
  TOpen = class(TControl)
  end;
  TOpenWin = class(TWinControl)
  end;
  TOpenLabel = class(TCustomLabel)
  end;

var
  Form: TForm = nil;
  Items: TList = nil;          { control number -> TItem; 0 is the window }
  Queue: array of TEvent;
  Current: TEvent;             { the one m9gui_next answered last }
  Asked: array of TItem;       { dialogs to show }
  Setting: Boolean = False;    { the program is at work: the change is not the user's }
  Shown: Boolean = False;

function TItem.Control: TControl;
begin
  if C is TControl then Result := TControl(C) else Result := nil;
end;

{ On macOS a timer rings while the program waits for the mouse or a key,
  and the wait goes on: the event would lie in the queue until the mouse
  moves.  One of our own ends it. }
procedure Wake;
begin
  {$IFDEF LCLcocoa}
  NSApp.postEvent_atStart(
    NSEvent.otherEventWithType_location_modifierFlags_timestamp_windowNumber_context_subtype_data1_data2(
      NSApplicationDefined, NSZeroPoint, 0, 0, 0, nil, 0, 0, 0), False);
  {$ENDIF}
end;

procedure Push(Id, E: LongInt; X: LongInt = 0; Y: LongInt = 0; Button: LongInt = 0);
var
  N: Integer;
begin
  if Setting then Exit;
  N := High(Queue);
  { the mouse moves faster than a program looks }
  if (E = Ord(eMouseMove)) and (N >= 0) and (Queue[N].Control = Id) and (Queue[N].Event = E) then Dec(N);
  Inc(N);
  if N = 0 then Wake;
  SetLength(Queue, N + 1);
  Queue[N].Control := Id;
  Queue[N].Event := E;
  Queue[N].X := X;
  Queue[N].Y := Y;
  Queue[N].Button := Button;
end;

{ one of these is enough in the queue, with the latest X }
procedure PushOnce(Id, E: LongInt; X: LongInt = 0);
var
  I: Integer;
begin
  for I := 0 to High(Queue) do
    if (Queue[I].Event = E) and (Queue[I].Control = Id) then
    begin
      Queue[I].X := X;
      Exit;
    end;
  Push(Id, E, X);
end;

procedure TItem.Click(Sender: TObject);
begin
  Push(Id, Ord(eClick));
end;

procedure TItem.DblClick(Sender: TObject);
begin
  Push(Id, Ord(eDblClick));
end;

procedure TItem.Change(Sender: TObject);
begin
  if Kind = kSpinEdit then
  begin
    { the LCL tells of the text and of the value it is: once is enough }
    if (TSpinEdit(C).Value = Last) and not Setting then Exit;
    Last := TSpinEdit(C).Value;
  end;
  Push(Id, Ord(eChange));
end;

{ a box ticked is a change and a click }
procedure TItem.Toggle(Sender: TObject);
begin
  Push(Id, Ord(eChange));
  if (Kind = kRadioButton) and not TRadioButton(C).Checked then Exit;
  Push(Id, Ord(eClick));
end;

procedure TItem.Touch(Sender: TObject; ACol, ARow: Integer; const Value: string);
begin
  Touched := not Setting;
end;

procedure TItem.EditingDone(Sender: TObject);
begin
  { a grid tells of Enter, and of the editor that goes after it: a cell
    is done when it was changed, and once }
  if (Kind = kStringGrid) and not Touched then Exit;
  Touched := False;
  Push(Id, Ord(eEditingDone));
end;

procedure TItem.Select(Sender: TObject);
begin
  Push(Id, Ord(eSelection));
end;

procedure TItem.SelectionChange(Sender: TObject; User: Boolean);
begin
  if User then Push(Id, Ord(eSelection));
end;

procedure TItem.SelectCell(Sender: TObject; ACol, ARow: Integer);
begin
  if Shown then Push(Id, Ord(eSelection));
end;

procedure TItem.Enter(Sender: TObject);
begin
  Push(Id, Ord(eEnter));
end;

procedure TItem.Leave(Sender: TObject);
begin
  Push(Id, Ord(eExit));
end;

procedure TItem.Down(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  Push(Id, Ord(eMouseDown), X, Y, Ord(Button));
end;

procedure TItem.Move(Sender: TObject; Shift: TShiftState; X, Y: Integer);
begin
  Push(Id, Ord(eMouseMove), X, Y);
end;

procedure TItem.Up(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  Push(Id, Ord(eMouseUp), X, Y, Ord(Button));
end;

{ A splitter tells how far the mouse is from where it took hold.  When
  Gui has moved the splitter there, that is nothing again.  X and Y may be
  of before the last move, so the mouse is asked where it is now. }
procedure TItem.DragDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if Across then Grab := X else Grab := Y;
end;

procedure TItem.Drag(Sender: TObject; Shift: TShiftState; X, Y: Integer);
begin
  if ssLeft in Shift then Dragged;
end;

{ the last move may be part of letting go, and not told by itself }
procedure TItem.DragUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbLeft then Dragged;
end;

procedure TItem.Dragged;
var
  P: TPoint;
  X: Integer;
begin
  P := Control.ScreenToClient(Mouse.CursorPos);
  if Across then X := P.X else X := P.Y;
  if X <> Grab then PushOnce(Id, EvMoved, X - Grab);
end;

procedure TItem.Paint(Sender: TObject);
begin
  if Picture <> nil then TPaintBox(C).Canvas.Draw(0, 0, Picture);
end;

procedure TItem.Tick(Sender: TObject);
begin
  PushOnce(Id, Ord(eTimer));
end;

{ Gui asks for the size when it gets there. }
procedure TItem.Resize(Sender: TObject);
begin
  if (TForm(C).ClientWidth = Wide) and (TForm(C).ClientHeight = High) then Exit;
  Wide := TForm(C).ClientWidth;
  High := TForm(C).ClientHeight;
  PushOnce(Id, EvResized);
end;

{ The others hear the user again.  This comes before the window is gone:
  Windows would else give the keyboard to another program. }
procedure EndModal(T: TItem);
begin
  if not T.Modal then Exit;
  T.Modal := False;
  TWSCustomFormClass(TForm(T.C).WidgetSetClass).CloseModal(TForm(T.C));
  if T.Disabled <> nil then Screen.EnableForms(T.Disabled);
  T.Disabled := nil;
end;

{ The window is hidden, not freed: the Closed handler may still read it. }
procedure TItem.Close(Sender: TObject; var Action: TCloseAction);
begin
  Action := caHide;
  EndModal(Self);
  Push(Id, Ord(eClosed));
end;

function Failed(const Where: string; E: Exception): LongInt;
begin
  WriteLn(StdErr, 'm9gui: ', Where, ': ', E.Message);
  Flush(StdErr);     { a file or a pipe is not written line by line else }
  Result := -1;
end;

function TextOf(P: PChar; N: LongInt): string;
begin
  SetString(Result, P, N);
end;

function ItemAt(Id: LongInt): TItem;
begin
  if (Items = nil) or (Id < 0) or (Id >= Items.Count) then Result := nil
  else Result := TItem(Items[Id]);
end;

{ GTK 2 ends the whole process when there is no display.  So the display
  is asked for first, and its absence is an answer the program hears.
  The unit Interfaces makes the widget set, and so opens the display, as
  the library loads: before the program's first statement.  So for GTK 2
  it is not used, and m9gui_open does what it does. }
function HaveDisplay: Boolean;
{$IFDEF LCLgtk2}
var
  D: PDisplay;
begin
  D := XOpenDisplay(nil);
  Result := D <> nil;
  if Result then XCloseDisplay(D);
end;
{$ELSE}
begin
  Result := True;
end;
{$ENDIF}

{ In a caption & is a letter, and to the LCL a mark before one. }
function Marked(const S: string): string;
begin
  Result := StringReplace(S, '&', '&&', [rfReplaceAll]);
end;

function Unmarked(const S: string): string;
begin
  Result := StringReplace(S, '&&', '&', [rfReplaceAll]);
end;

function ColorOf(const S: string; None: TColor): TColor;
begin
  if Length(S) <> 7 then Result := None
  else Result := RGBToColor(StrToInt('$' + Copy(S, 2, 2)), StrToInt('$' + Copy(S, 4, 2)), StrToInt('$' + Copy(S, 6, 2)));
end;

{ the tree's lines, two blanks before one for each level }
procedure PutTree(T: TTreeView; const S: string);
var
  L: TStringList;
  Path: array of TTreeNode;
  I, D: Integer;
begin
  L := TStringList.Create;
  T.BeginUpdate;
  try
    L.Text := S;
    T.Items.Clear;
    SetLength(Path, 0);
    for I := 0 to L.Count - 1 do
    begin
      D := (Length(L[I]) - Length(TrimLeft(L[I]))) div 2;
      if D > Length(Path) then D := Length(Path);
      SetLength(Path, D + 1);
      if D = 0 then Path[D] := T.Items.Add(nil, Trim(L[I]))
      else Path[D] := T.Items.AddChild(Path[D - 1], Trim(L[I]));
    end;
  finally
    T.EndUpdate;
    L.Free;
  end;
end;

function TreeText(T: TTreeView): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to T.Items.Count - 1 do
  begin
    if I > 0 then Result := Result + #10;
    Result := Result + StringOfChar(' ', 2 * T.Items[I].Level) + T.Items[I].Text;
  end;
end;

{ lines as Gui has them: no line end after the last }
function LinesOf(L: TStrings): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to L.Count - 1 do
  begin
    if I > 0 then Result := Result + #10;
    Result := Result + L[I];
  end;
end;

procedure PutLines(L: TStrings; const S: string);
var
  New: TStringList;
  P, Q: Integer;
begin
  New := TStringList.Create;
  try
    if S <> '' then
    begin
      P := 1;
      for Q := 1 to Length(S) do
        if S[Q] = #10 then
        begin
          New.Add(Copy(S, P, Q - P));
          P := Q + 1;
        end;
      New.Add(Copy(S, P, Length(S)));
    end;
    L.Assign(New);
  finally
    New.Free;
  end;
end;

function ListOf(T: TItem): TStrings;
begin
  case T.Kind of
    kComboBox: Result := TComboBox(T.C).Items;
    kListBox: Result := TListBox(T.C).Items;
    kRadioGroup: Result := TRadioGroup(T.C).Items;
  else
    Result := nil;
  end;
end;

procedure PutText(T: TItem; const S: string);
var
  D: TDateTime;
begin
  case T.Kind of
    kWindow:
      begin
        T.Title := S;
        TForm(T.C).Caption := {$IFDEF LCLcocoa} Marked(S) {$ELSE} S {$ENDIF};
      end;
    kEdit: TEdit(T.C).Text := S;
    kMemo: TMemo(T.C).Text := S;
    kLabel: TLabel(T.C).Caption := S;
    kPanel: TPanel(T.C).Caption := S;
    kButton, kCheckBox, kRadioButton, kRadioGroup, kGroupBox: TOpen(T.C).Caption := Marked(S);
    kTabSheet: TTabSheet(T.C).Caption := S;
    kComboBox: TComboBox(T.C).Text := S;
    kDateEdit:
      if (Length(S) = 10) and TryEncodeDate(StrToIntDef(Copy(S, 1, 4), 0), StrToIntDef(Copy(S, 6, 2), 0),
                                            StrToIntDef(Copy(S, 9, 2), 0), D)
      then TDateEdit(T.C).Date := D
      else TDateEdit(T.C).Date := NullDate;
    kMenuItem: if S = '-' then TMenuItem(T.C).Caption := S else TMenuItem(T.C).Caption := Marked(S);
    kAction: TAction(T.C).Caption := Marked(S);
    kOpenDialog, kSaveDialog: TOpenDialog(T.C).FileName := S;
  end;
end;

function HasText(K: TKind): Boolean;
begin
  Result := K in [kWindow, kEdit, kMemo, kLabel, kPanel, kButton, kCheckBox, kRadioButton, kRadioGroup, kGroupBox,
                  kTabSheet, kComboBox, kDateEdit, kMenuItem, kAction, kOpenDialog, kSaveDialog];
end;

function ReadText(T: TItem): string;
begin
  case T.Kind of
    kWindow: Result := T.Title;
    kEdit: Result := TEdit(T.C).Text;
    kMemo: Result := StringReplace(TMemo(T.C).Text, #13#10, #10, [rfReplaceAll]);
    kLabel: Result := TLabel(T.C).Caption;
    kPanel: Result := TPanel(T.C).Caption;
    kButton, kCheckBox, kRadioButton, kRadioGroup, kGroupBox: Result := Unmarked(TOpen(T.C).Caption);
    kTabSheet: Result := TTabSheet(T.C).Caption;
    kComboBox: Result := TComboBox(T.C).Text;
    kDateEdit:
      if TDateEdit(T.C).Date = NullDate then Result := ''
      else Result := FormatDateTime('yyyy"-"mm"-"dd', TDateEdit(T.C).Date);
    kMenuItem: Result := Unmarked(TMenuItem(T.C).Caption);
    kAction: Result := Unmarked(TAction(T.C).Caption);
    kOpenDialog, kSaveDialog:
      { with / on Windows too, which takes it: a handler that looks for the
        last one is then right everywhere }
      Result := StringReplace(TOpenDialog(T.C).FileName, PathDelim, '/', [rfReplaceAll]);
  else
    Result := '';
  end;
end;

{ mouse events, for what has no use of its own for the mouse }
procedure Mouses(T: TItem);
begin
  with TOpen(T.C) do
  begin
    OnClick := @T.Click;
    OnDblClick := @T.DblClick;
    OnMouseDown := @T.Down;
    OnMouseMove := @T.Move;
    OnMouseUp := @T.Up;
  end;
end;

procedure Focuses(T: TItem);
begin
  TOpenWin(T.C).OnEnter := @T.Enter;
  TOpenWin(T.C).OnExit := @T.Leave;
end;

{ what every window needs; T.C is there }
procedure MakeWindow(T: TItem; const Title: string; W, H: Integer);
var
  F: TForm;
begin
  F := TForm(T.C);
  T.Win := T;
  F.ShowHint := True;
  PutText(T, Title);
  F.ClientWidth := W;
  F.ClientHeight := H;
  if F = Form then F.Position := poScreenCenter else F.Position := poMainFormCenter;
  F.OnClose := @T.Close;
  T.Wide := W;
  T.High := H;
  F.OnResize := @T.Resize;
end;

function m9gui_open(Title: PChar; N, W, H: LongInt): LongInt; cdecl;
var
  T: TItem;
begin
  Result := -1;
  if (Form <> nil) or not HaveDisplay then Exit;
  try
    { The program around this library is M9, where 0.0 / 0.0 is a NaN and
      not a signal.  A Free Pascal PROGRAM arms the floating-point traps;
      this library, on Linux, was measured to leave them masked (mxcsr
      1fa0, 2026-12-24).  Windows and macOS have not been looked at, so
      it is said here. }
    SetExceptionMask([exInvalidOp, exDenormalized, exZeroDivide,
                      exOverflow, exUnderflow, exPrecision]);
    {$IFDEF LCLgtk2}
    CreateWidgetset(TGtk2WidgetSet);
    {$ENDIF}
    Application.Initialize;
    { a date reads as Gui writes it, whatever the country }
    DefaultFormatSettings.DateSeparator := '-';
    Application.CreateForm(TForm, Form);
    Application.ShowHint := True;
    Items := TList.Create;
    T := TItem.Create;
    T.Kind := kWindow;
    T.C := Form;
    Items.Add(T);
    MakeWindow(T, TextOf(Title, N), W, H);
    Result := 0;
  except
    on E: Exception do Result := Failed('open', E);
  end;
end;

{ makes the control of T.Kind; what every control needs is m9gui_add's }
procedure Make(T, P: TItem);
var
  M: TMenuItem;
  F: TForm;
begin
  F := TForm(T.Win.C);           { it finds the actions whose short cuts it knows }
  case T.Kind of
    kLabel:
      begin
        T.C := TLabel.Create(F);
        TLabel(T.C).AutoSize := False;
        TLabel(T.C).WordWrap := True;
        TLabel(T.C).ShowAccelChar := False;
        Mouses(T);
      end;
    kEdit:
      begin
        T.C := TEdit.Create(F);
        TEdit(T.C).AutoSize := False;
        TEdit(T.C).OnChange := @T.Change;
        TEdit(T.C).OnEditingDone := @T.EditingDone;
        Focuses(T);
      end;
    kButton:
      begin
        T.C := TButton.Create(F);
        TButton(T.C).OnClick := @T.Click;
        Focuses(T);
      end;
    kPanel:
      begin
        T.C := TPanel.Create(F);
        TPanel(T.C).BevelOuter := bvNone;   { its inside is all of it, as in a page }
        Mouses(T);
      end;
    kMemo:
      begin
        T.C := TMemo.Create(F);
        TMemo(T.C).ScrollBars := ssAutoVertical;
        TMemo(T.C).OnChange := @T.Change;
        TMemo(T.C).OnEditingDone := @T.EditingDone;
        Focuses(T);
      end;
    kCheckBox:
      begin
        T.C := TCheckBox.Create(F);
        TCheckBox(T.C).AutoSize := False;
        TCheckBox(T.C).OnChange := @T.Toggle;
        Focuses(T);
      end;
    kRadioButton:
      begin
        T.C := TRadioButton.Create(F);
        TRadioButton(T.C).AutoSize := False;
        TRadioButton(T.C).OnChange := @T.Toggle;
        Focuses(T);
      end;
    kRadioGroup:
      begin
        T.C := TRadioGroup.Create(F);
        TRadioGroup(T.C).OnSelectionChanged := @T.Click;
      end;
    kComboBox:
      begin
        T.C := TComboBox.Create(F);
        TComboBox(T.C).AutoSize := False;
        TComboBox(T.C).OnChange := @T.Change;
        TComboBox(T.C).OnSelect := @T.Select;
        TComboBox(T.C).OnEditingDone := @T.EditingDone;
        Focuses(T);
      end;
    kListBox:
      begin
        T.C := TListBox.Create(F);
        TListBox(T.C).OnClick := @T.Click;
        TListBox(T.C).OnDblClick := @T.DblClick;
        TListBox(T.C).OnSelectionChange := @T.SelectionChange;
        Focuses(T);
      end;
    kSpinEdit:
      begin
        T.C := TSpinEdit.Create(F);
        TSpinEdit(T.C).AutoSize := False;
        TSpinEdit(T.C).MaxValue := 100;
        TSpinEdit(T.C).OnChange := @T.Change;
        TSpinEdit(T.C).OnEditingDone := @T.EditingDone;
        Focuses(T);
      end;
    kDateEdit:
      begin
        T.C := TDateEdit.Create(F);
        TDateEdit(T.C).AutoSize := False;
        TDateEdit(T.C).DateOrder := doYMD;
        TDateEdit(T.C).OnChange := @T.Change;
        Focuses(T);
      end;
    kProgressBar: T.C := TProgressBar.Create(F);
    kTrackBar:
      begin
        T.C := TTrackBar.Create(F);
        TTrackBar(T.C).OnChange := @T.Change;
        Focuses(T);
      end;
    kImage:
      begin
        T.C := TImage.Create(F);
        Mouses(T);
      end;
    kGroupBox: T.C := TGroupBox.Create(F);
    kScrollBox: T.C := TScrollBox.Create(F);
    kPageControl:
      begin
        T.C := TPageControl.Create(F);
        TPageControl(T.C).OnChange := @T.Change;
      end;
    kTabSheet:
      begin
        T.C := TTabSheet.Create(F);
        TTabSheet(T.C).PageControl := TPageControl(P.C);
      end;
    kSplitter:
      begin
        T.C := TPanel.Create(F);
        TPanel(T.C).BevelOuter := bvNone;
        TPanel(T.C).OnMouseDown := @T.DragDown;
        TPanel(T.C).OnMouseMove := @T.Drag;
        TPanel(T.C).OnMouseUp := @T.DragUp;
        T.Across := True;
        TPanel(T.C).Cursor := crHSplit;
      end;
    kStringGrid:
      begin
        T.C := TStringGrid.Create(F);
        TStringGrid(T.C).AutoAdvance := aaNone;    { Enter ends the editing where it is }
        TStringGrid(T.C).OnSelection := @T.SelectCell;
        TStringGrid(T.C).OnDblClick := @T.DblClick;
        TStringGrid(T.C).OnSetEditText := @T.Touch;
        TStringGrid(T.C).OnEditingDone := @T.EditingDone;
        Focuses(T);
      end;
    kTreeView:
      begin
        T.C := TTreeView.Create(F);
        TTreeView(T.C).ReadOnly := True;
        TTreeView(T.C).OnSelectionChanged := @T.Select;
        TTreeView(T.C).OnClick := @T.Click;
        TTreeView(T.C).OnDblClick := @T.DblClick;
        Focuses(T);
      end;
    kPaintBox, kChart:
      begin
        T.C := TPaintBox.Create(F);
        TPaintBox(T.C).OnPaint := @T.Paint;
        Mouses(T);
      end;
    kMainMenu:
      begin
        T.C := TMainMenu.Create(F);
        F.Menu := TMainMenu(T.C);
      end;
    kPopupMenu: T.C := TPopupMenu.Create(F);
    kMenuItem:
      begin
        M := TMenuItem.Create(F);
        T.C := M;
        M.OnClick := @T.Click;
        if P.C is TMenu then TMenu(P.C).Items.Add(M) else TMenuItem(P.C).Add(M);
      end;
    kActionList: T.C := TActionList.Create(F);
    kAction:
      begin
        T.C := TAction.Create(F);
        TAction(T.C).ActionList := TActionList(P.C);
        TAction(T.C).DisableIfNoHandler := False;
        TAction(T.C).OnExecute := @T.Click;
      end;
    kTimer:
      begin
        T.C := TTimer.Create(F);
        TTimer(T.C).OnTimer := @T.Tick;
      end;
    kOpenDialog: T.C := TOpenDialog.Create(F);
    kSaveDialog:
      begin
        T.C := TSaveDialog.Create(F);
        TSaveDialog(T.C).Options := TSaveDialog(T.C).Options + [ofOverwritePrompt];
      end;
  end;
end;

function m9gui_add(Kind, Parent: LongInt; Text: PChar; N, X, Y, W, H: LongInt): LongInt; cdecl;
var
  T, P: TItem;
begin
  Result := -1;
  P := ItemAt(Parent);
  if (P = nil) or (Kind < 0) or (Kind > Ord(High(TKind))) then Exit;
  Setting := True;
  try
    try
      T := TItem.Create;
      T.Kind := TKind(Kind);
      T.Id := Items.Count;
      if T.Kind = kWindow then
      begin
        T.C := TForm.CreateNew(Application);
        MakeWindow(T, TextOf(Text, N), W, H);
        Exit(Items.Add(T));
      end;
      T.Win := P.Win;
      Make(T, P);
      if T.Kind <> kTabSheet then
        if T.Control <> nil then
        begin
          T.Control.SetBounds(X, Y, W, H);
          T.Control.Parent := TWinControl(P.C);
        end;
      if HasText(T.Kind) then PutText(T, TextOf(Text, N));
      Result := Items.Add(T);
    except
      on E: Exception do Result := Failed('add', E);
    end;
  finally
    Setting := False;
  end;
end;

function m9gui_bounds(Control, X, Y, W, H: LongInt): LongInt; cdecl;
var
  T: TItem;
begin
  Result := -1;
  T := ItemAt(Control);
  if (T = nil) or (T.Control = nil) or (T.Kind = kWindow) then Exit;
  Result := 0;
  if T.Kind = kTabSheet then Exit;    { the tabs see to that }
  try
    T.Control.SetBounds(X, Y, W, H);
  except
    on E: Exception do Result := Failed('bounds', E);
  end;
end;

function m9gui_width(Window: LongInt): LongInt; cdecl;
var
  T: TItem;
begin
  T := ItemAt(Window);
  if (T = nil) or (T.Kind <> kWindow) then Result := 0 else Result := TForm(T.C).ClientWidth;
end;

function m9gui_height(Window: LongInt): LongInt; cdecl;
var
  T: TItem;
begin
  T := ItemAt(Window);
  if (T = nil) or (T.Kind <> kWindow) then Result := 0 else Result := TForm(T.C).ClientHeight;
end;

{ where the program is.  A library on macOS is not told its name. }
function Home: string;
begin
  {$IFDEF LCLcocoa}
  Result := ExtractFilePath(string(NSBundle.mainBundle.executablePath.UTF8String));
  {$ELSE}
  Result := ExtractFilePath(ParamStr(0));
  {$ENDIF}
end;

{ a picture's file is beside the program }
function PathOf(const S: string): string;
begin
  if FilenameIsAbsolute(S) then Result := S
  else Result := Home + S;
end;

function PutString(T: TItem; Prop, I, J: LongInt; const S: string): Boolean;
var
  F: TFileStream;
  L: TStringList;
  K: Integer;
begin
  Result := True;
  if (Prop = PCell) and (T.Kind = kStringGrid) then
  begin
    TStringGrid(T.C).Cells[I, J] := S;
    Exit;
  end;
  if (Prop = PContent) and (T.Kind = kSaveDialog) then
  begin
    F := TFileStream.Create(TSaveDialog(T.C).FileName, fmCreate);
    try
      if S <> '' then F.WriteBuffer(S[1], Length(S));
    finally
      F.Free;
    end;
    Exit;
  end;
  if (Prop < 0) or (Prop > Ord(High(TProp))) then Exit(False);
  case TProp(Prop) of
    pText:
      if HasText(T.Kind) then PutText(T, S) else Exit(False);
    pColor:
      begin
        if T.Control = nil then Exit(False);
        T.Control.Color := ColorOf(S, clDefault);
        if T.Kind = kLabel then TLabel(T.C).Transparent := S = '';
      end;
    pFontColor:
      if T.Control = nil then Exit(False) else T.Control.Font.Color := ColorOf(S, clDefault);
    pHint:
      if T.Kind = kAction then TAction(T.C).Hint := S
      else if T.Control <> nil then T.Control.Hint := S
      else Exit(False);
    pTextHint:
      if T.Kind = kEdit then TEdit(T.C).TextHint := S else Exit(False);
    pItems:
      if T.Kind = kTreeView then PutTree(TTreeView(T.C), S)
      else if ListOf(T) <> nil then PutLines(ListOf(T), S)
      else Exit(False);
    pPicture:
      begin
        if T.Kind <> kImage then Exit(False);
        if S = '' then TImage(T.C).Picture.Clear
        else
          try
            TImage(T.C).Picture.LoadFromFile(PathOf(S));
          except
            { as a page does: there is no picture, and the program goes on }
            on E: Exception do Failed('the picture ' + S, E);
          end;
      end;
    pTitles:
      begin
        if T.Kind <> kStringGrid then Exit(False);
        L := TStringList.Create;
        try
          PutLines(L, S);
          with TStringGrid(T.C) do
            for K := 0 to L.Count - 1 do
              if (FixedRows > 0) and (FixedCols + K < ColCount) then Cells[FixedCols + K, 0] := L[K];
        finally
          L.Free;
        end;
      end;
    pShortCut:
      if T.Kind = kMenuItem then TMenuItem(T.C).ShortCut := TextToShortCut(S)
      else if T.Kind = kAction then TAction(T.C).ShortCut := TextToShortCut(S)
      else Exit(False);
    pTitle:
      if T.C is TOpenDialog then TOpenDialog(T.C).Title := S else Exit(False);
    pFilter:
      if T.C is TOpenDialog then TOpenDialog(T.C).Filter := S else Exit(False);
    pDefaultExt:
      if T.C is TOpenDialog then TOpenDialog(T.C).DefaultExt := S else Exit(False);
  else
    Exit(False);
  end;
end;

{ FALSE when there is no such text }
function GetString(T: TItem; Prop, I, J: LongInt; out S: string): Boolean;
var
  F: TFileStream;
begin
  Result := True;
  S := '';
  if (Prop = PCell) and (T.Kind = kStringGrid) then
    S := TStringGrid(T.C).Cells[I, J]
  else if (Prop = PContent) and (T.Kind = kOpenDialog) then
  begin
    F := TFileStream.Create(TOpenDialog(T.C).FileName, fmOpenRead or fmShareDenyNone);
    try
      SetLength(S, F.Size);
      if S <> '' then F.ReadBuffer(S[1], Length(S));
    finally
      F.Free;
    end;
  end
  else if (Prop = Ord(pText)) and HasText(T.Kind) then S := ReadText(T)
  else if (Prop = Ord(pItems)) and (T.Kind = kTreeView) then S := TreeText(TTreeView(T.C))
  else if (Prop = Ord(pItems)) and (ListOf(T) <> nil) then S := LinesOf(ListOf(T))
  else if (Prop = Ord(pHint)) and (T.Kind = kAction) then S := TAction(T.C).Hint
  else if (Prop = Ord(pHint)) and (T.Control <> nil) then S := T.Control.Hint
  else if (Prop = Ord(pShortCut)) and (T.Kind = kAction) then S := ShortCutToText(TAction(T.C).ShortCut)
  else if (Prop = Ord(pShortCut)) and (T.Kind = kMenuItem) then S := ShortCutToText(TMenuItem(T.C).ShortCut)
  else Result := False;
end;

function m9gui_set_str(Control, Prop, I, J: LongInt; Text: PChar; N: LongInt): LongInt; cdecl;
var
  T: TItem;
begin
  Result := -1;
  T := ItemAt(Control);
  if T = nil then Exit;
  Setting := True;
  try
    try
      if PutString(T, Prop, I, J, TextOf(Text, N)) then Result := 0;
    except
      on E: Exception do Result := Failed('set_str', E);
    end;
  finally
    Setting := False;
  end;
end;

function m9gui_str_len(Control, Prop, I, J: LongInt): LongInt; cdecl;
var
  T: TItem;
  S: string;
begin
  Result := -1;
  T := ItemAt(Control);
  if T = nil then Exit;
  try
    if GetString(T, Prop, I, J, S) then Result := Length(S);
  except
    on E: Exception do Result := Failed('str_len', E);
  end;
end;

function m9gui_str(Control, Prop, I, J: LongInt; Buf: PChar; Cap: LongInt): LongInt; cdecl;
var
  T: TItem;
  S: string;
begin
  Result := -1;
  T := ItemAt(Control);
  if T = nil then Exit;
  try
    if not GetString(T, Prop, I, J, S) then Exit;
    Result := Min(Length(S), Cap);
    if Result > 0 then Move(S[1], Buf^, Result);
  except
    on E: Exception do Result := Failed('str', E);
  end;
end;

function StyleOf(V: LongInt): TFontStyles;
begin
  Result := [];
  if V and 1 <> 0 then Include(Result, fsBold);
  if V and 2 <> 0 then Include(Result, fsItalic);
  if V and 4 <> 0 then Include(Result, fsUnderline);
  if V and 8 <> 0 then Include(Result, fsStrikeOut);
end;

function PutInt(T: TItem; Prop, I, V: LongInt): Boolean;
const
  Bevels: array[0..2] of TPanelBevel = (bvNone, bvLowered, bvRaised);
  Sides: array[0..2] of TAlignment = (taLeftJustify, taCenter, taRightJustify);
  Middles: array[0..2] of TAlignment = (taCenter, taLeftJustify, taRightJustify);
var
  O: TItem;
begin
  Result := True;
  case Prop of
    PWidth:
      begin
        if T.Kind <> kStringGrid then Exit(False);
        TStringGrid(T.C).ColWidths[I] := V;
        Exit;
      end;
    PRun:
      begin
        if not (T.C is TOpenDialog) then Exit(False);
        SetLength(Asked, Length(Asked) + 1);
        Asked[High(Asked)] := T;
        Exit;
      end;
    PMoved:
      begin
        if T.Kind <> kSplitter then Exit(False);
        T.Across := V <> 0;
        if T.Across then T.Control.Cursor := crHSplit else T.Control.Cursor := crVSplit;
        Exit;
      end;
  end;
  if (Prop < 0) or (Prop > Ord(High(TProp))) then Exit(False);
  case TProp(Prop) of
    pFontHeight: if T.Control = nil then Exit(False) else T.Control.Font.Height := V;
    pFontStyle: if T.Control = nil then Exit(False) else T.Control.Font.Style := StyleOf(V);
    pEnabled:
      case T.Kind of
        kMenuItem: TMenuItem(T.C).Enabled := V <> 0;
        kAction: TAction(T.C).Enabled := V <> 0;
        kTimer: TTimer(T.C).Enabled := V <> 0;
      else
        if T.Control = nil then Exit(False) else T.Control.Enabled := V <> 0;
      end;
    pVisible:
      case T.Kind of
        kMenuItem: TMenuItem(T.C).Visible := V <> 0;
        kAction: TAction(T.C).Visible := V <> 0;
        kWindow, kTabSheet: Exit(False);
      else
        if T.Control = nil then Exit(False) else T.Control.Visible := V <> 0;
      end;
    pPopupMenu:
      begin
        O := ItemAt(V);
        if (T.Control = nil) or (O = nil) or (O.Kind <> kPopupMenu) then Exit(False);
        T.Control.PopupMenu := TPopupMenu(O.C);
      end;
    pAlignment:
      begin
        if (V < 0) or (V > 2) then Exit(False);
        case T.Kind of
          kLabel: TLabel(T.C).Alignment := Sides[V];
          kEdit: TEdit(T.C).Alignment := Sides[V];
          kPanel: TPanel(T.C).Alignment := Middles[V];
        else
          Exit(False);
        end;
      end;
    pVerticalAlign:
      if (T.Kind = kLabel) and (V >= 0) and (V <= 2) then TLabel(T.C).Layout := TTextLayout(V) else Exit(False);
    pWordWrap:
      if T.Kind = kLabel then TLabel(T.C).WordWrap := V <> 0
      else if T.Kind = kMemo then
      begin
        TMemo(T.C).WordWrap := V <> 0;
        if V <> 0 then TMemo(T.C).ScrollBars := ssAutoVertical else TMemo(T.C).ScrollBars := ssAutoBoth;
      end
      else Exit(False);
    pAutoSize: if not (T.Kind in [kLabel, kButton, kCheckBox, kRadioButton]) then Exit(False);   { Gui does it }
    pReadOnly:
      case T.Kind of
        kEdit: TEdit(T.C).ReadOnly := V <> 0;
        kMemo: TMemo(T.C).ReadOnly := V <> 0;
        kSpinEdit: TSpinEdit(T.C).ReadOnly := V <> 0;
        kDateEdit: TDateEdit(T.C).ReadOnly := V <> 0;
      else
        Exit(False);
      end;
    pMaxLength:
      if T.Kind = kEdit then TEdit(T.C).MaxLength := V
      else if T.Kind = kMemo then TMemo(T.C).MaxLength := V
      else Exit(False);
    pEchoMode:
      if T.Kind <> kEdit then Exit(False)
      else if V = 1 then TEdit(T.C).EchoMode := emPassword
      else TEdit(T.C).EchoMode := emNormal;
    pDefault: if T.Kind = kButton then TButton(T.C).Default := V <> 0 else Exit(False);
    pCancel: if T.Kind = kButton then TButton(T.C).Cancel := V <> 0 else Exit(False);
    pBevelOuter:
      if (T.Kind = kPanel) and (V >= 0) and (V <= 2) then TPanel(T.C).BevelOuter := Bevels[V] else Exit(False);
    pChecked:
      case T.Kind of
        kCheckBox: TCheckBox(T.C).Checked := V <> 0;
        kRadioButton: TRadioButton(T.C).Checked := V <> 0;
        kMenuItem: TMenuItem(T.C).Checked := V <> 0;
        kAction: TAction(T.C).Checked := V <> 0;
      else
        Exit(False);
      end;
    pItemIndex:
      case T.Kind of
        kComboBox: TComboBox(T.C).ItemIndex := Min(V, TComboBox(T.C).Items.Count - 1);
        kListBox: TListBox(T.C).ItemIndex := Min(V, TListBox(T.C).Items.Count - 1);
        kRadioGroup: TRadioGroup(T.C).ItemIndex := Min(V, TRadioGroup(T.C).Items.Count - 1);
        kTreeView:
          if (V < 0) or (V >= TTreeView(T.C).Items.Count) then TTreeView(T.C).Selected := nil
          else TTreeView(T.C).Selected := TTreeView(T.C).Items[V];
      else
        Exit(False);
      end;
    pColumns: if (T.Kind = kRadioGroup) and (V > 0) then TRadioGroup(T.C).Columns := V else Exit(False);
    pComboStyle:
      if T.Kind <> kComboBox then Exit(False)
      else if V = 1 then TComboBox(T.C).Style := csDropDownList
      else TComboBox(T.C).Style := csDropDown;
    pMinValue:
      case T.Kind of
        kSpinEdit: TSpinEdit(T.C).MinValue := V;
        kProgressBar: TProgressBar(T.C).Min := V;
        kTrackBar: TTrackBar(T.C).Min := V;
      else
        Exit(False);
      end;
    pMaxValue:
      case T.Kind of
        kSpinEdit: TSpinEdit(T.C).MaxValue := V;
        kProgressBar: TProgressBar(T.C).Max := V;
        kTrackBar: TTrackBar(T.C).Max := V;
      else
        Exit(False);
      end;
    pValue:
      case T.Kind of
        kSpinEdit: TSpinEdit(T.C).Value := V;
        kProgressBar: TProgressBar(T.C).Position := V;
        kTrackBar: TTrackBar(T.C).Position := V;
      else
        Exit(False);
      end;
    pIncrement: if T.Kind = kSpinEdit then TSpinEdit(T.C).Increment := V else Exit(False);
    pStretch: if T.Kind = kImage then TImage(T.C).Stretch := V <> 0 else Exit(False);
    pProportional: if T.Kind = kImage then TImage(T.C).Proportional := V <> 0 else Exit(False);
    pCenter: if T.Kind = kImage then TImage(T.C).Center := V <> 0 else Exit(False);
    pActivePage:
      begin
        O := ItemAt(V);
        if (T.Kind <> kPageControl) or (O = nil) or (O.Kind <> kTabSheet) then Exit(False);
        TPageControl(T.C).ActivePage := TTabSheet(O.C);
      end;
    pColCount, pRowCount, pFixedCols, pFixedRows, pDefaultColWidth, pEditing, pRow, pCol:
      begin
        if T.Kind <> kStringGrid then Exit(False);
        with TStringGrid(T.C) do
          case TProp(Prop) of
            pColCount: ColCount := Max(V, 0);
            pRowCount: RowCount := Max(V, 0);
            pFixedCols: FixedCols := Max(V, 0);
            pFixedRows: FixedRows := Max(V, 0);
            pDefaultColWidth: DefaultColWidth := V;
            pEditing: if V <> 0 then Options := Options + [goEditing] else Options := Options - [goEditing];
            pRow: Row := V;
            pCol: Col := V;
          end;
      end;
    pInterval: if T.Kind = kTimer then TTimer(T.C).Interval := V else Exit(False);
  else
    Exit(False);
  end;
end;

{ the size that shows all of a control; Wrap is the width a label that
  wraps has }
procedure Want(T: TItem; Wrap: LongInt; out W, H: Integer);
begin
  W := 0;
  H := 0;
  if T.Kind = kLabel then
  begin
    if not TLabel(T.C).WordWrap then Wrap := 0;
    TOpenLabel(T.C).CalculateSize(Wrap, W, H);
  end
  else TOpen(T.C).CalculatePreferredSize(W, H, False);
end;

function GetInt(T: TItem; Prop, I: LongInt): LongInt;
var
  W, H: Integer;
begin
  Result := NoValue;
  case Prop of
    PMoved, PMouseX: Exit(Current.X);
    PMouseY: Exit(Current.Y);
    PMouseButton: Exit(Current.Button);
    PWantW, PWantH:
      begin
        if T.Control = nil then Exit;
        Want(T, I, W, H);
        if Prop = PWantW then Exit(W) else Exit(H);
      end;
  end;
  if (Prop < 0) or (Prop > Ord(High(TProp))) then Exit;
  case TProp(Prop) of
    pEnabled:
      case T.Kind of
        kMenuItem: Result := Ord(TMenuItem(T.C).Enabled);
        kAction: Result := Ord(TAction(T.C).Enabled);
        kTimer: Result := Ord(TTimer(T.C).Enabled);
      else
        if T.Control <> nil then Result := Ord(T.Control.Enabled);
      end;
    pVisible:
      case T.Kind of
        kMenuItem: Result := Ord(TMenuItem(T.C).Visible);
        kAction: Result := Ord(TAction(T.C).Visible);
      else
        if T.Control <> nil then Result := Ord(T.Control.Visible);
      end;
    pChecked:
      case T.Kind of
        kCheckBox: Result := Ord(TCheckBox(T.C).Checked);
        kRadioButton: Result := Ord(TRadioButton(T.C).Checked);
        kMenuItem: Result := Ord(TMenuItem(T.C).Checked);
        kAction: Result := Ord(TAction(T.C).Checked);
      end;
    pItemIndex:
      case T.Kind of
        { typed or chosen, the text says which: GTK's own answer is the chosen one alone }
        kComboBox: Result := TComboBox(T.C).Items.IndexOf(TComboBox(T.C).Text);
        kListBox: Result := TListBox(T.C).ItemIndex;
        kRadioGroup: Result := TRadioGroup(T.C).ItemIndex;
        kTreeView:
          if TTreeView(T.C).Selected = nil then Result := -1
          else Result := TTreeView(T.C).Selected.AbsoluteIndex;
      end;
    pMinValue:
      case T.Kind of
        kSpinEdit: Result := TSpinEdit(T.C).MinValue;
        kProgressBar: Result := TProgressBar(T.C).Min;
        kTrackBar: Result := TTrackBar(T.C).Min;
      end;
    pMaxValue:
      case T.Kind of
        kSpinEdit: Result := TSpinEdit(T.C).MaxValue;
        kProgressBar: Result := TProgressBar(T.C).Max;
        kTrackBar: Result := TTrackBar(T.C).Max;
      end;
    pValue:
      case T.Kind of
        kSpinEdit: Result := TSpinEdit(T.C).Value;
        kProgressBar: Result := TProgressBar(T.C).Position;
        kTrackBar: Result := TTrackBar(T.C).Position;
      end;
    pActivePage:
      if T.Kind = kPageControl then
      begin
        Result := 0;
        for W := 1 to Items.Count - 1 do
          if TItem(Items[W]).C = TPageControl(T.C).ActivePage then Result := W;
      end;
    pColCount: if T.Kind = kStringGrid then Result := TStringGrid(T.C).ColCount;
    pRowCount: if T.Kind = kStringGrid then Result := TStringGrid(T.C).RowCount;
    pRow: if T.Kind = kStringGrid then Result := TStringGrid(T.C).Row;
    pCol: if T.Kind = kStringGrid then Result := TStringGrid(T.C).Col;
    pInterval: if T.Kind = kTimer then Result := TTimer(T.C).Interval;
  end;
end;

function m9gui_set_int(Control, Prop, I, V: LongInt): LongInt; cdecl;
var
  T: TItem;
begin
  Result := -1;
  T := ItemAt(Control);
  if T = nil then Exit;
  Setting := True;
  try
    try
      if PutInt(T, Prop, I, V) then Result := 0;
    except
      on E: Exception do Result := Failed('set_int', E);
    end;
  finally
    Setting := False;
  end;
end;

function m9gui_int(Control, Prop, I: LongInt): LongInt; cdecl;
var
  T: TItem;
begin
  Result := NoValue;
  T := ItemAt(Control);
  if T = nil then Exit;
  try
    Result := GetInt(T, Prop, I);
  except
    on E: Exception do Failed('int', E);
  end;
end;

{ A program draws on a bitmap of the box's size, which stays: the box is
  painted from it whenever the desktop asks. }
function m9gui_draw(Control, What, X1, Y1, X2, Y2: LongInt; Text: PChar; N: LongInt): LongInt; cdecl;
var
  T: TItem;
  S: string;
  Old: TBrushStyle;
begin
  Result := -1;
  T := ItemAt(Control);
  if (T = nil) or not (T.C is TPaintBox) then Exit;
  try
    S := TextOf(Text, N);
    Result := 0;
    if What = DAsk then
    begin
      PushOnce(T.Id, Ord(ePaint));
      Exit;
    end;
    if What = DClear then
    begin
      if T.Picture = nil then T.Picture := TBitmap.Create;
      T.Picture.SetSize(Max(T.Control.Width, 1), Max(T.Control.Height, 1));
      T.Picture.Canvas.Font := TPaintBox(T.C).Font;
      T.Picture.Canvas.Brush.Style := bsSolid;
      T.Picture.Canvas.Brush.Color := T.Control.GetRGBColorResolvingParent;
      T.Picture.Canvas.FillRect(0, 0, T.Picture.Width, T.Picture.Height);
      T.Picture.Canvas.Pen.Style := psSolid;
      T.Picture.Canvas.Pen.Width := 1;
      T.Picture.Canvas.Pen.Color := ColorToRGB(clWindowText);
      T.Picture.Canvas.Brush.Style := bsClear;
      Exit;
    end;
    if What = DShow then
    begin
      T.Control.Invalidate;
      Exit;
    end;
    if T.Picture = nil then Exit;      { before the first Paint: it draws then }
    with T.Picture.Canvas do
      case What of
        DPen:
          if S = '' then Pen.Style := psClear
          else
          begin
            Pen.Style := psSolid;
            Pen.Color := ColorOf(S, clBlack);
            Pen.Width := X1;
          end;
        DBrush:
          if S = '' then Brush.Style := bsClear
          else
          begin
            Brush.Style := bsSolid;
            Brush.Color := ColorOf(S, clWhite);
          end;
        DLine: Line(X1, Y1, X2, Y2);
        DBox:
          { without a pen the LCL leaves the last row and column out }
          if Pen.Style = psClear then
          begin
            if Brush.Style <> bsClear then FillRect(X1, Y1, X2, Y2);
          end
          else Rectangle(X1, Y1, X2, Y2);
        DEllipse: Ellipse(X1, Y1, X2, Y2);
        DText:
          begin
            Old := Brush.Style;
            Brush.Style := bsClear;       { no box behind the letters }
            TextOut(X1, Y1, S);
            Brush.Style := Old;
          end;
      else
        Result := -1;
      end;
  except
    on E: Exception do Result := Failed('draw', E);
  end;
end;

{ The window was made with its first control.  With a menu, GTK 2 then has
  two sizes for it, with the menu and without, and goes from one to the
  other for ever.  Made anew, it knows all that is in it. }
procedure Fresh(T: TItem);
begin
  if not T.Seen and TForm(T.C).HandleAllocated then TOpenWin(T.C).DestroyHandle;
  T.Seen := True;
end;

{ A modal window is what the LCL's ShowModal makes of it, but for the
  loop in it: that waits for the answer, and here the program's own loop
  goes on, which hears of this window alone. }
function m9gui_window(Control, What, By: LongInt): LongInt; cdecl;
var
  T, B: TItem;
  F: TForm;
begin
  Result := -1;
  T := ItemAt(Control);
  if (T = nil) or (T.Kind <> kWindow) then Exit;
  F := TForm(T.C);
  try
    Result := 0;
    if What = WClose then
    begin
      if F.Visible then F.Close;
      Exit;
    end;
    if F.Visible then
    begin
      F.ShowOnTop;
      Exit;
    end;
    B := ItemAt(By);
    if (What = WModal) and (B <> nil) and (B.C is TForm) and TForm(B.C).Visible then
    begin
      F.PopupMode := pmExplicit;
      F.PopupParent := TForm(B.C);
    end
    else F.PopupMode := pmNone;
    F.ActiveControl := nil;       { the first field has the keyboard, each time }
    Fresh(T);
    if What = WModal then
    begin
      if WidgetSet.GetLCLCapability(lcModalWindow) = LCL_CAPABILITY_NO then T.Disabled := Screen.DisableForms(F);
      T.Modal := True;
    end;
    F.Show;
    if What = WModal then
    begin
      {$IFDEF LCLgtk2}
      gtk_window_set_modal(PGtkWindow(F.Handle), True);
      {$ENDIF}
      TWSCustomFormClass(F.WidgetSetClass).ShowModal(F);
    end;
  except
    on E: Exception do
    begin
      EndModal(T);
      Result := Failed('window', E);
    end;
  end;
end;

{ 0: ask m9gui_next for the events.  (The page answers 1.) }
function m9gui_show: LongInt; cdecl;
begin
  Result := -1;
  if Form = nil then Exit;
  try
    Fresh(ItemAt(0));
    Form.Show;
    {$IFDEF LCLcocoa}
    { started by its name and not from a bundle, it would stay behind }
    NSApp.setActivationPolicy(NSApplicationActivationPolicyRegular);
    NSApp.activateIgnoringOtherApps(True);
    {$ENDIF}
    Shown := True;
    Result := 0;
  except
    on E: Exception do Result := Failed('show', E);
  end;
end;

{ A dialog waits for its answer, so it is shown here, where no handler
  is at work, and the answer is an event. }
procedure ShowDialogs;
var
  T: TItem;
  I: Integer;
begin
  while Length(Asked) > 0 do
  begin
    T := Asked[0];
    for I := 1 to High(Asked) do Asked[I - 1] := Asked[I];
    SetLength(Asked, Length(Asked) - 1);
    { with no folder GTK opens at "Recently Used", where no name can be
      typed and Open answers with none }
    if (TOpenDialog(T.C).InitialDir = '') and (ExtractFilePath(TOpenDialog(T.C).FileName) = '') then
      TOpenDialog(T.C).InitialDir := GetCurrentDir;
    if TOpenDialog(T.C).Execute and (TOpenDialog(T.C).FileName <> '') then Push(T.Id, Ord(eAccept));
  end;
end;

function m9gui_next(Control: PLongInt): LongInt; cdecl;
var
  I: Integer;
begin
  Result := -1;
  if not Shown then Exit;
  try
    { NOT HandleMessage, which processes what there is and then waits
      for more in the same call: a click was queued and went unanswered
      until the mouse moved.  The queue is looked at between the two. }
    while not Application.Terminated do
    begin
      ShowDialogs;
      Application.ProcessMessages;
      if Length(Queue) > 0 then Break;
      Application.Idle(True);
      if Length(Queue) > 0 then Break;
    end;
    if Length(Queue) = 0 then Exit;
    Current := Queue[0];
    Control^ := Current.Control;
    Result := Current.Event;
    for I := 1 to High(Queue) do Queue[I - 1] := Queue[I];
    SetLength(Queue, Length(Queue) - 1);
  except
    on E: Exception do Result := Failed('next', E);
  end;
end;

{ Only a page parks a program.  The name is here because Gui links it. }
procedure m9gui_park; cdecl;
begin
end;

exports
  m9gui_open, m9gui_add, m9gui_bounds, m9gui_width, m9gui_height, m9gui_set_str, m9gui_str_len, m9gui_str,
  m9gui_set_int, m9gui_int, m9gui_draw, m9gui_window, m9gui_show, m9gui_next, m9gui_park;

begin
end.
