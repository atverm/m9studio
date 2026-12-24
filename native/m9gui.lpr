library m9gui;

{ m9gui is Gui's window on the desktop: the LCL behind plain C names.

  A control is its index in a list, and text is UTF-8 octets with a
  length, so nothing of Pascal's crosses.  Nothing here calls into M9:
  an LCL event is queued, and m9gui_next answers the queue.  No Pascal
  exception leaves either; every entry catches, says so on stderr, and
  answers -1.

  Build: build-native.sh. }

{$mode objfpc}{$H+}

uses
  {$IFDEF LCLgtk2} xlib, InterfaceBase, Gtk2Int, {$ELSE} Interfaces, {$ENDIF}
  Classes, SysUtils, Math, Forms, Controls, StdCtrls, ExtCtrls;

const
  EvClick = 0;    { Gui.Event, in its order }
  EvChange = 1;
  EvClosed = 2;
  EvResized = 3;  { Gui's own }
  KLabel = 0;
  KEdit = 1;
  KButton = 2;
  KPanel = 3;

type
  TEvent = record
    Control, Event: LongInt;
  end;

  TSink = class
    procedure Click(Sender: TObject);
    procedure Change(Sender: TObject);
    procedure Resize(Sender: TObject);
    procedure Close(Sender: TObject; var Action: TCloseAction);
  end;

var
  Form: TForm = nil;
  Sink: TSink = nil;
  Items: TList = nil;          { control number -> TControl; 0 is the window }
  Queue: array of TEvent;
  Setting: Boolean = False;    { SetText is at work: its change is not the user's }
  Shown: Boolean = False;
  Wide: Integer = 0;           { the inside, as Gui last heard of it }
  High_: Integer = 0;

procedure Push(C, E: LongInt);
begin
  SetLength(Queue, Length(Queue) + 1);
  Queue[High(Queue)].Control := C;
  Queue[High(Queue)].Event := E;
end;

procedure TSink.Click(Sender: TObject);
begin
  Push(TControl(Sender).Tag, EvClick);
end;

procedure TSink.Change(Sender: TObject);
begin
  if not Setting then Push(TControl(Sender).Tag, EvChange);
end;

{ One is enough in the queue: Gui asks for the size when it gets there. }
procedure TSink.Resize(Sender: TObject);
var
  I: Integer;
begin
  if (Form.ClientWidth = Wide) and (Form.ClientHeight = High_) then Exit;
  Wide := Form.ClientWidth;
  High_ := Form.ClientHeight;
  for I := 0 to High(Queue) do if Queue[I].Event = EvResized then Exit;
  Push(0, EvResized);
end;

{ The window is hidden, not freed: the Closed handler may still read it. }
procedure TSink.Close(Sender: TObject; var Action: TCloseAction);
begin
  Action := caHide;
  Push(0, EvClosed);
end;

function Failed(const Where: string; E: Exception): LongInt;
begin
  WriteLn(StdErr, 'm9gui: ', Where, ': ', E.Message);
  Result := -1;
end;

function TextOf(P: PChar; N: LongInt): string;
begin
  SetString(Result, P, N);
end;

function ItemAt(C: LongInt): TControl;
begin
  if (Items = nil) or (C < 0) or (C >= Items.Count) then Result := nil
  else Result := TControl(Items[C]);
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

function m9gui_open(Title: PChar; N, W, H: LongInt): LongInt; cdecl;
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
    Application.CreateForm(TForm, Form);
    Sink := TSink.Create;
    Items := TList.Create;
    Items.Add(Form);
    Form.Caption := TextOf(Title, N);
    Form.ClientWidth := W;
    Form.ClientHeight := H;
    Form.Position := poScreenCenter;
    Form.OnClose := @Sink.Close;
    Wide := W;
    High_ := H;
    Form.OnResize := @Sink.Resize;
    Result := 0;
  except
    on E: Exception do Result := Failed('open', E);
  end;
end;

function m9gui_add(Kind, Parent: LongInt; Text: PChar; N, X, Y, W, H: LongInt): LongInt; cdecl;
var
  C, P: TControl;
  S: string;
begin
  Result := -1;
  P := ItemAt(Parent);
  if not ((P is TForm) or (P is TPanel)) then Exit;
  try
    S := TextOf(Text, N);
    case Kind of
      KLabel:
        begin
          C := TLabel.Create(Form);
          TLabel(C).AutoSize := False;
          TLabel(C).WordWrap := True;
          TLabel(C).ShowAccelChar := False;
          TLabel(C).Caption := S;
        end;
      KEdit:
        begin
          C := TEdit.Create(Form);
          TEdit(C).AutoSize := False;
          TEdit(C).Text := S;
          TEdit(C).OnChange := @Sink.Change;
        end;
      KButton:
        begin
          C := TButton.Create(Form);
          TButton(C).Caption := StringReplace(S, '&', '&&', [rfReplaceAll]);
          TButton(C).OnClick := @Sink.Click;
        end;
      KPanel:
        begin
          C := TPanel.Create(Form);
          TPanel(C).BevelOuter := bvNone;   { its inside is all of it, as in a page }
        end;
    else
      Exit;
    end;
    C.Tag := Items.Count;
    C.SetBounds(X, Y, W, H);
    C.Parent := TWinControl(P);
    Result := Items.Add(C);
  except
    on E: Exception do Result := Failed('add', E);
  end;
end;

function m9gui_bounds(Control, X, Y, W, H: LongInt): LongInt; cdecl;
var
  C: TControl;
begin
  Result := -1;
  C := ItemAt(Control);
  if (C = nil) or (C = Form) then Exit;
  try
    C.SetBounds(X, Y, W, H);
    Result := 0;
  except
    on E: Exception do Result := Failed('bounds', E);
  end;
end;

function m9gui_width: LongInt; cdecl;
begin
  if Form = nil then Result := 0 else Result := Form.ClientWidth;
end;

function m9gui_height: LongInt; cdecl;
begin
  if Form = nil then Result := 0 else Result := Form.ClientHeight;
end;

function m9gui_set_text(Control: LongInt; Text: PChar; N: LongInt): LongInt; cdecl;
var
  C: TControl;
  S: string;
begin
  Result := -1;
  C := ItemAt(Control);
  if C = nil then Exit;
  try
    S := TextOf(Text, N);
    Setting := True;
    try
      if C is TEdit then TEdit(C).Text := S
      else if C is TButton then TButton(C).Caption := StringReplace(S, '&', '&&', [rfReplaceAll])
      else if C is TLabel then TLabel(C).Caption := S
      else Form.Caption := S;
    finally
      Setting := False;
    end;
    Result := 0;
  except
    on E: Exception do Result := Failed('set_text', E);
  end;
end;

function ReadText(C: TControl): string;
begin
  if C is TEdit then Result := TEdit(C).Text
  else if C is TButton then Result := StringReplace(TButton(C).Caption, '&&', '&', [rfReplaceAll])
  else if C is TLabel then Result := TLabel(C).Caption
  else Result := Form.Caption;
end;

function m9gui_text_len(Control: LongInt): LongInt; cdecl;
var
  C: TControl;
begin
  Result := -1;
  C := ItemAt(Control);
  if C = nil then Exit;
  try
    Result := Length(ReadText(C));
  except
    on E: Exception do Result := Failed('text_len', E);
  end;
end;

function m9gui_text(Control: LongInt; Buf: PChar; Cap: LongInt): LongInt; cdecl;
var
  C: TControl;
  S: string;
begin
  Result := -1;
  C := ItemAt(Control);
  if C = nil then Exit;
  try
    S := ReadText(C);
    Result := Min(Length(S), Cap);
    if Result > 0 then Move(S[1], Buf^, Result);
  except
    on E: Exception do Result := Failed('text', E);
  end;
end;

{ 0: ask m9gui_next for the events.  (The page answers 1.) }
function m9gui_show: LongInt; cdecl;
begin
  Result := -1;
  if Form = nil then Exit;
  try
    Form.Show;
    Shown := True;
    Result := 0;
  except
    on E: Exception do Result := Failed('show', E);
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
      Application.ProcessMessages;
      if Length(Queue) > 0 then Break;
      Application.Idle(True);
      if Length(Queue) > 0 then Break;
    end;
    if Length(Queue) = 0 then Exit;
    Control^ := Queue[0].Control;
    Result := Queue[0].Event;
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
  m9gui_open, m9gui_add, m9gui_bounds, m9gui_width, m9gui_height, m9gui_set_text, m9gui_text_len, m9gui_text,
  m9gui_show, m9gui_next, m9gui_park;

begin
end.
