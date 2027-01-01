library {$IFDEF CODEEDIT} m9code {$ELSE} m9gui {$ENDIF};

{ m9gui is Gui's window on the desktop: the LCL behind plain C names.

  A control is its index in a list, and text is UTF-8 octets with a
  length, so nothing of Pascal's crosses.  Nothing here calls into M9:
  an LCL event is queued, and m9gui_next answers the queue.  No Pascal
  exception leaves either; every entry catches, says so on stderr, and
  answers -1.

  With -dCODEEDIT it is the library m9code, which has CodeEdit too:
  SynEdit draws its text and has the keyboard, the clipboard and undo.
  What the text means it is told by the program.  Only programs with a
  CodeEdit take it along.

  Build: build-native.sh. }

{$mode objfpc}{$H+}
{$IFDEF LCLcocoa}{$modeswitch objectivec1}{$ENDIF}
{$WARN 5024 OFF} { events have parameters that not each handler needs }

uses
  {$IFDEF LCLcocoa} CocoaAll, MacOSAll, {$ENDIF}
  {$IF DEFINED(LCLgtk2)} {$IFDEF CODEEDIT} m9first, {$ENDIF} xlib, gtk2, Gtk2Int,
  {$ELSEIF DEFINED(LCLgtk3)} {$IFDEF CODEEDIT} m9first, {$ENDIF} xlib, Gtk3Int, LazGtk3, LazGdk3, LazGLib2, Gtk3Widgets,
  {$ELSE} Interfaces, {$ENDIF}
  {$IFDEF UNIX} BaseUnix, {$ENDIF}
  {$IFDEF CODEEDIT} SynEdit, SynEditTypes, SynEditHighlighter, SynEditMiscClasses, SynEditKeyCmds, SynGutter, SynEditWrappedView, {$ENDIF}
  Process, LazUTF8,
  InterfaceBase, WSForms, Classes, SysUtils, Math, LCLType, LCLPlatformDef, LCLProc, LazFileUtils, Graphics, Forms, Controls, StdCtrls,
  ExtCtrls, ComCtrls, Spin, EditBtn, Grids, Menus, ActnList, Dialogs, LMessages, LCLIntf, Clipbrd,
  IntfGraphics, FPImage, GraphType;

type
  { Gui.Kind, Gui.Prop and Gui.Event, in their order: test/names.sh holds
    the four lists to each other }
  TKind = (kWindow, kLabel, kEdit, kButton, kPanel, kMemo, kCheckBox, kRadioButton, kRadioGroup,
    kComboBox, kListBox, kSpinEdit, kDateEdit, kProgressBar, kTrackBar, kImage, kGroupBox,
    kScrollBox, kPageControl, kTabSheet, kSplitter, kStringGrid, kTreeView, kPaintBox,
    kMainMenu, kPopupMenu, kMenuItem, kActionList, kAction, kTimer, kOpenDialog, kSaveDialog, kChart,
    kSelectDirectoryDialog, kCodeEdit, kToolBar, kToolButton, kStatusBar, kProcess, kSurface,
    kConnection, kQuery, kDBGrid, kDBEdit, kDBMemo, kDBCheckBox, kDBText, kDBNavigator,
    kMapChart, kPlotChart, kDBComboBox, kCard, kAlert, kBadge, kColorButton);   { Connection to DBNavigator are Gui's alone: it makes them as others }

  TProp = (pText, pColor, pFontColor, pFontHeight, pFontStyle, pEnabled, pVisible, pHint, pPopupMenu,
    pAlignment, pVerticalAlign, pWordWrap, pAutoSize, pReadOnly, pMaxLength, pTextHint, pEchoMode,
    pDefault, pCancel, pAction, pBevelOuter, pChecked, pItems, pItemIndex, pColumns, pComboStyle,
    pMinValue, pMaxValue, pValue, pIncrement, pPicture, pStretch, pProportional, pCenter, pActivePage,
    pColCount, pRowCount, pFixedCols, pFixedRows, pDefaultColWidth, pTitles, pEditing, pRow, pCol,
    pShortCut, pInterval, pTitle, pFilter, pDefaultExt, pChartStyle, pBottomTitle, pLeftTitle,
    pModalResult, pModified, pSelText, pExecutable, pParameters, pCurrentDirectory, pEnvironment, pExitCode,
    pProjection, pWest, pEast, pSouth, pNorth, pGraticule, pBackdrop, pDetail, pBorders, pLakes, pZoom,
    pStyle, pVariant, pOutline, pDismissible, pSize, pTip, pScheme, pUserEdit,
    pParent, pWindowLeft, pWindowTop, pWindowWidth, pWindowHeight,
    pScreenCount, pScreenLeft, pScreenTop, pScreenWidth, pScreenHeight, pInitialDir);
  { UserEdit is Gui's alone, of a MapChart; Parent moves a control to another
    window (docking); then a window's place, and the screens }

  TNews = (eClick, eDblClick, eChange, eEditingDone, eSelection, eEnter, eExit, eMouseDown, eMouseMove,
    eMouseUp, ePaint, eTimer, eAccept, eResize, eClosed, eShow, eReturn,
    eCloseQuery, eKeyDown, eOutput, eEnded, eScroll, ePosted, eFailed, eAnswer, eWheel, eHover);   { Scroll to Answer are Data's }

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
  PColors = 110;
  PMarks = 111;
  PInput = 112;
  POutput = 113;
  PStop = 114;
  PFocus = 115;
  PRemove = 116;
  PKey = 117;
  PCommand = 118;
  PSelect = 119;
  PGrip = 120;
  PInsideX = 121;
  PInsideY = 122;
  PTab = 123;
  PClip = 124;
  PDark = 127;
  PTogether = 129;
  PShades = 130;
  { the inks of a CodeEdit, by Gui.Ink's order: code's, then Markdown's }
  InkNames: array[0..11] of string = ('Plain', 'Keyword', 'Number', 'String', 'Comment', 'Wrong',
    'Heading', 'Strong', 'Emphasis', 'Code', 'Quote', 'Link');
  NoValue = Low(LongInt);
  DAsk = 0; DPen = 1; DBrush = 2; DLine = 3; DBox = 4; DEllipse = 5; DText = 6;
  DClear = 7; DShow = 8; DFrame = 9; DMarks = 10; DPolygon = 11; DPolyline = 12; DPixels = 13;
  DSvg = 14;                   { a page's: here Gui makes the pixels }
  WShow = 1; WModal = 2; WClose = 3; WForce = 4;
  Enough = 1 shl 20;    { what a program wrote and nobody took: then it waits }

type
  TEvent = record
    Control, Event: LongInt;
    X, Y, Button: LongInt;       { of a mouse event; X is how far, of Moved }
    Grip: LongInt;               { of a Surface's: the handle under the mouse, or 0 }
    Key: string;
  end;

  TItem = class;
  TBootTabs = class;

{$IFDEF LCLgtk3}
  { Lazarus 4.8's GTK 3 status bar shows no text: its PanelUpdate,
    SetPanelText and Update are empty.  There the line under the window
    is a panel that says SimpleText at its left. }
  TStatusLine = class(TPanel)
  private
    function GetSimple: TCaption;
    procedure SetSimple(const V: TCaption);
  public
    constructor Create(AOwner: TComponent); override;
    property SimpleText: TCaption read GetSimple write SetSimple;
  end;
{$ELSE}
  TStatusLine = TStatusBar;
{$ENDIF}

  { a program that runs beside this one }
  TRunner = class(TComponent)
  public
    Item: TItem;
    P: TProcess;
    Clock: TTimer;
    Got, Given: string;          { what it wrote; the part that is being fetched }
    Code: LongInt;
    Ending: QWord;               { when it was asked to end }
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function Runs: Boolean;
    procedure Fork(Sender: TObject);
    procedure Start;
    procedure Stop;
    procedure Kill(Hard: Boolean);
    procedure Read;
    procedure Take;
    procedure Tick(Sender: TObject);
  end;

  TItem = class
    Kind: TKind;
    C: TComponent;
    Id: LongInt;
    Win: TItem;                  { the window it stands in; a window's is itself }
    Title: string;               { of a window: macOS takes an & out of the one it shows }
    Wide, High: Integer;         { of a window: its inside, as Gui last heard of it }
    Sized: Boolean;              { of a window: its size set by the program (WindowWidth, WindowHeight) }
    Modal, Seen: Boolean;        { of a window: it is, and it was shown before }
    Disabled: TList;             { of a modal one: the windows that wait }
    Picture: TBitmap;            { of a PaintBox: what was drawn }
    Grab: Integer;               { of a Splitter: where the mouse has it }
    Across: Boolean;
    Last: Integer;               { of a SpinEdit: the value it told last }
    Touched: Boolean;            { of a grid: a cell was typed in }
    Leaving: Boolean;            { of a window: the program agreed to its closing }
    Quiet: Boolean;              { of a list: the program is setting it, and nothing it does is the user's }
    Wanted: TWinControl;         { of a window: what is to have the keyboard when it is seen }
    Sheet: TItem;                { the Surface it stands on, where it is only seen }
    Boot: Boolean;               { of a window: Style = Bootstrap (docs/style-plan.md) }
    Variant: Integer;            { of a button: Bootstrap's variant, 0 none; drawn in a later step }
    Outline: Boolean;
    Dismiss: Boolean;            { of an Alert: it has a close button }
    Size: Integer;               { of a button or a field: 0 normal, 1 small, 2 large (Bootstrap's -sm, -lg) }
    Strip: TBootTabs;            { of a page control of a Bootstrap window: its drawn tabs }
    BootField: Boolean;          { an Edit or a Memo of a Bootstrap window: .form-control's look; its Tag is this item }
    GtkStyled: Boolean;          { its widget takes the class m9boot of the Studio's GTK style sheet: a field, a page control }
    Together: Boolean;           { of a window: one of those that come to the front together (Gui.Together) }
    Wrapper: TComponent;         { of a CodeEdit: SynEdit's line wrapping, when WordWrap }
    procedure Bounded(Sender: TObject);
    procedure NavButton(Sender: TToolButton; State: Integer);
    procedure NavPaint(Sender: TObject);
    procedure PanelRings(Sender: TObject);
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
    procedure Wheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
    procedure Drag(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure DragUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure Dragged;
    procedure DragDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure Paint(Sender: TObject);
    procedure Body(Sender: TObject);
    procedure Tick(Sender: TObject);
    procedure Resize(Sender: TObject);
    procedure Activated(Sender: TObject);
    procedure Close(Sender: TObject; var Action: TCloseAction);
    procedure KeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure TabPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
    procedure TreePopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
    {$IFDEF CODEEDIT}
    procedure Status(Sender: TObject; Changes: TSynStatusChanges);
    procedure LineLook(Sender: TObject; Line: Integer; var Special: Boolean; Look: TSynSelectedColor);
    procedure Why(Sender: TObject; Info: PHintInfo);
    procedure CodeMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure CodeKey(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure CodeExit(Sender: TObject);
    procedure Rested(Sender: TObject);
    {$ENDIF}
  end;

  {$IFDEF CODEEDIT}
  { from column From, which counts characters from 1, Len characters }
  TSpan = record
    From, Len, Ink: Integer;
  end;
  TMark = record
    Row, Col: Integer;
    Why: string;
  end;

  { The highlighter knows no language.  It has a list of spans for each
    line, and gives them back to SynEdit. }
  TInk = class(TSynCustomHighlighter)
  public
    Rows: array of array of TSpan;
    Marks: array of TMark;
    Shades: array of TPoint;           { a debugger's lines: X the row, Y 0 a breakpoint, 1 stopped }
    Look: array[0..High(InkNames), Boolean] of TSynHighlighterAttributes;   { by ink, and with a mark }
    Scheme: string;                    { '' the desktop's colours, or 'Classic' }
    Text: string;
    Here, Past, K, Ink: Integer;       { the token is Text from Here up to Past }
    MarkA, MarkB: Integer;             { the marked word, in bytes }
    AtEnd, Marked: Boolean;
    constructor Create(AOwner: TComponent); override;
    procedure Colour(E: TSynEdit);
    procedure PutColors(const S: string);
    procedure PutMarks(const S: string);
    procedure PutShades(const S: string);
    function MarkOf(Row: Integer): Integer;
    function ShadeOf(Row: Integer): Integer;
    function ByteAt(Col: Integer): Integer;
    procedure SetLine(const NewValue: string; LineNumber: Integer); override;
    procedure Next; override;
    function GetEol: Boolean; override;
    function GetToken: string; override;
    procedure GetTokenEx(out TokenStart: PChar; out TokenLength: Integer); override;
    function GetTokenAttribute: TSynHighlighterAttributes; override;
    function GetTokenKind: Integer; override;
    function GetTokenPos: Integer; override;
    function GetDefaultAttribute(Index: Integer): TSynHighlighterAttributes; override;
  end;

  { A note beside a code editor: what the word under the mouse is, or the
    parameters of the call the cursor is in.  Lines end with #10; a part
    between #1 and #2 is bold (the parameter that is being written). }
  TTip = class(THintWindow)
  public
    Said: string;
    procedure Paint; override;
    procedure Say(const S: string; const At: TPoint; AFont: TFont);
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  end;
  {$ENDIF}

  { The LCL draws a cross in a paint box that is being designed.  A chart is
    to be seen there too. }
  { a look at the desktop's appearance once a second: drawn controls are
    drawn again when it turns light or dark, for their buffers hold the
    colours of the time they were drawn }
  TWatch = class
    WasDark: Boolean;
    procedure Tick(Sender: TObject);
  end;

  { Bootstrap's card: a panel with rounded corners and a border, and its
    Caption a header 32 pixels high across the top; Bootstrap 5.3's
    colours, light and dark (docs/style-plan.md) }
  { a panel, not a custom control: on GTK 3 the keyboard's Tab does not
    find what stands in a custom control (2026-12-26, Boot's buttons) }
  {$IFDEF LCLwin32}
  { a tab page of a Bootstrap window: after its own painting it paints the
    border and the focus ring of each field on it (Rings), as a panel and
    a card do.  Win32 draws no rounded border round a field itself, and a
    tab page has no OnPaint to hang Rings on }
  TBootSheet = class(TTabSheet)
  protected
    procedure WMPaint(var Message: TLMPaint); message LM_PAINT;
  end;
  {$ENDIF}

  TCard = class(TCustomPanel)
  public
    constructor Create(AOwner: TComponent); override;
  protected
    procedure Paint; override;
    procedure TextChanged; override;
  end;

  { a button of a window of Style = Bootstrap: drawn in Bootstrap 5.3's
    colours for its variant, filled or outlined, at rest, under the mouse,
    pressed and disabled, with a ring when it has the keyboard.  Space and
    Enter press it; as the form's default or cancel control Enter or
    Escape does, as a native button. }
  { Bootstrap's progress bar: its track and its bar, drawn }
  TBootProgress = class(TCustomControl)
  private
    FMin, FMax, FPosition: Integer;
    procedure SetMin(V: Integer);
    procedure SetMax(V: Integer);
    procedure SetPosition(V: Integer);
  public
    constructor Create(AOwner: TComponent); override;
    property Min: Integer read FMin write SetMin;
    property Max: Integer read FMax write SetMax;
    property Position: Integer read FPosition write SetPosition;
  protected
    procedure Paint; override;
  end;

  { Bootstrap's tabs (.nav-tabs), drawn over a page control's own row of
    tabs, at its size: what stands in the pages stays where it was.  A
    click on a tab shows its page and sends Change, as a click on the
    page control's own. }
  TBootTabs = class(TCustomControl)
  public
    Pages: TPageControl;
    Item: TItem;
    Over: Integer;
    procedure Place;
    function TabAt(X: Integer): Integer;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseLeave; override;
  end;

  { Bootstrap's alert: a message in its variant's colours, and a close
    button at its right when it is Dismissible, which sends Closed }
  TBootAlert = class(TCustomPanel)
  public
    Item: TItem;
    constructor Create(AOwner: TComponent); override;
  protected
    procedure Paint; override;
    procedure TextChanged; override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  end;

  { Bootstrap's badge: a small bold label on its variant's colour }
  TBootBadge = class(TCustomControl)
  public
    Item: TItem;
  protected
    procedure Paint; override;
    procedure TextChanged; override;
  end;

  { a check box or a radio button of a Bootstrap window: .form-check-input
    drawn (a box, or a circle; the primary colour with a white tick or dot
    when it is on), its caption beside it; Space and a click turn it, a
    radio button turns off the others of its container; OnChange tells }
  { the ColorButton: the LCL's, whose colour dialog on GTK 3 reads GTK's
    colour chooser as the old colour selection it is not, and answers
    another colour than the one chosen (Lazarus' gtk3wsdialogs.pp,
    2026-12-27); on GTK 3 it asks the chooser itself }
  TM9ColorButton = class(TColorButton)
  protected
    procedure ShowColorDialog; override;
  end;

  TBootCheck = class(TCustomControl)
  private
    FChecked, FKey: Boolean;
    procedure SetChecked(V: Boolean);
  public
    Item: TItem;
    Radio: Boolean;
    OnChange: TNotifyEvent;
    constructor Create(AOwner: TComponent); override;
    procedure Click; override;
    property Checked: Boolean read FChecked write SetChecked;
  protected
    procedure Paint; override;
    procedure TextChanged; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure KeyUp(var Key: Word; Shift: TShiftState); override;
    procedure DoEnter; override;
    procedure DoExit; override;
  end;

  TBootButton = class(TCustomControl)
  private
    FOver, FDown, FKey: Boolean;
    FLook: TTimer;                 { while it is under the mouse: is it still? }
    procedure Look(Sender: TObject);
  public
    Item: TItem;
    constructor Create(AOwner: TComponent); override;
    procedure ExecuteDefaultAction; override;
    procedure ExecuteCancelAction; override;
  protected
    procedure Paint; override;
    procedure TextChanged; override;
    procedure EnabledChanged; override;
    procedure MouseEnter; override;
    procedure MouseLeave; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure KeyUp(var Key: Word; Shift: TShiftState); override;
    procedure DoEnter; override;
    procedure DoExit; override;
  end;

  TPlot = class(TPaintBox)
  public
    Item: TItem;
    procedure Paint; override;
  end;

  { A handle, or a side, of the frame on a Surface.  Two more are never
    drawn: what has the keyboard there, and what takes the mouse. }
  TGrip = class(TCustomControl)
  public
    Item: TItem;
    At: Integer;                 { 1 to 8 a handle, 0 a side }
    Corner: Boolean;             { a mark of what is chosen with others }
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  end;

  { A Surface is a form in the window of another.  What is made to stand on
    it is csDesigning: the LCL draws it, and asks the form's designer first
    about every message.  The form itself is not, or Windows gives it a
    title bar. }
  TSheet = class(TForm)
  public
    Item: TItem;
    Keys, Glass: TGrip;
    Grips: array[0..11] of TGrip;      { the four sides, then the handles }
    Corners: TList;                    { the marks, four for each place }
    Held, Twice: Boolean;              { a button is down; for the second time }
    Last: TPoint;                      { where it went down before, and when }
    When: QWord;
    Pressed: Integer;                  { the handle it went down on, or 0 }
    procedure Design;
    procedure Making(Yes: Boolean);
    procedure Press(const Screen: TPoint; Button, Grip: LongInt; Shift: TShiftState);
    procedure Tell(E: TNews; const Screen: TPoint; Button, Grip: LongInt; const Mods: string = '');
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure Frame(X, Y, W, H, How: Integer);
    procedure Marks(const S: string);
  end;

  TDesigner = class(TIDesigner)
  public
    Sheet: TSheet;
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
  Watch: TWatch = nil;

{ A number is written and read with a point, whatever the country: the
  C library's numbers (m9's Fmt.Fixed among them) follow LC_NUMERIC, and
  loading the LCL, and starting GTK, set it from the desktop's.  A
  Swedish desktop's comma went into the files a program wrote
  (examples/Curve's stations, 2026-12-27). }
{$IFDEF UNIX}
function c_setlocale(category: LongInt; locale: PChar): PChar; cdecl; external 'c' name 'setlocale';
{$ENDIF}
procedure NumbersInC;
begin
  {$IFDEF LINUX} c_setlocale(1, 'C'); {$ENDIF}      { LC_NUMERIC is 1 in glibc }
  {$IFDEF DARWIN} c_setlocale(4, 'C'); {$ENDIF}     { and 4 in macOS }
end;

{ the editing keys: Ctrl with Z, Shift+Z, X, C, V, A }
function EditKey(K: TShortCut): Boolean;
begin
  Result := (K = ShortCut(VK_Z, [ssCtrl])) or (K = ShortCut(VK_Z, [ssCtrl, ssShift])) or (K = ShortCut(VK_X, [ssCtrl]))
            or (K = ShortCut(VK_C, [ssCtrl])) or (K = ShortCut(VK_V, [ssCtrl])) or (K = ShortCut(VK_A, [ssCtrl]));
end;

{ the short cut a menu item takes.  On a Mac Ctrl is Cmd, as every Mac
  program has it, and the menu has a key before the control does.  On GTK
  and Windows the LCL gives a key to the control that has the keyboard
  first, and then to a menu item that has it too: there an editing key
  stays the control's alone, and the item has none, so that a field, the
  code editor and the designer each do it once }
function MenuKey(K: TShortCut): TShortCut;
begin
  Result := K;
  {$IFDEF LCLcocoa}
  if K and scCtrl <> 0 then Result := (K and not scCtrl) or scMeta;
  {$ELSE}
  if EditKey(K) then Result := 0;
  {$ENDIF}
end;

{ On a Mac the short cuts a program writes with Ctrl are Cmd's, as every
  Mac program has them }
function MacKey(K: TShortCut): TShortCut;
begin
  Result := K;
  {$IFDEF LCLcocoa}
  if K and scCtrl <> 0 then Result := (K and not scCtrl) or scMeta;
  {$ENDIF}
end;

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

procedure Push(Id, E: LongInt; X: LongInt = 0; Y: LongInt = 0; Button: LongInt = 0; const Key: string = ''; Grip: LongInt = 0);
var
  N: Integer;
begin
  if Setting then Exit;
  { on a Surface a control is only seen; a chart is drawn all the same }
  if (E <> Ord(ePaint)) and (E < EvResized) and (Items[Id] <> nil) and (TItem(Items[Id]).Sheet <> nil) then Exit;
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
  Queue[N].Key := Key;
  Queue[N].Grip := Grip;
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

{ A menu item of one of the editing keys (Ctrl or Cmd with Z, Shift+Z, X,
  C, V, A) does its work at once in a text field or a code editor that has
  the keyboard, as the key would there: by way of the program it would
  come after the next keys were typed.  Elsewhere the program hears it. }
function EditedHere(M: TMenuItem): Boolean;
var
  A: TWinControl;
  K: TShortCut;
  Cmd: Integer;
  {$IFDEF CODEEDIT}
const
  Does: array[0..5] of TSynEditorCommand = (ecUndo, ecRedo, ecCut, ecCopy, ecPaste, ecSelectAll);
  {$ENDIF}
begin
  Result := False;
  K := M.ShortCut;
  if K and scMeta <> 0 then K := (K and not scMeta) or scCtrl;
  if K = ShortCut(VK_Z, [ssCtrl]) then Cmd := 0
  else if K = ShortCut(VK_Z, [ssCtrl, ssShift]) then Cmd := 1
  else if K = ShortCut(VK_X, [ssCtrl]) then Cmd := 2
  else if K = ShortCut(VK_C, [ssCtrl]) then Cmd := 3
  else if K = ShortCut(VK_V, [ssCtrl]) then Cmd := 4
  else if K = ShortCut(VK_A, [ssCtrl]) then Cmd := 5
  else Exit;
  A := Screen.ActiveControl;
  if A = nil then Exit;
  {$IFDEF CODEEDIT}
  if A is TSynEdit then
  begin
    TSynEdit(A).CommandProcessor(Does[Cmd], '', nil);
    Exit(True);
  end;
  {$ENDIF}
  if not (A is TCustomEdit) then Exit;
  case Cmd of
    0: TCustomEdit(A).Undo;
    1: ;
    2: TCustomEdit(A).CutToClipboard;
    3: TCustomEdit(A).CopyToClipboard;
    4: TCustomEdit(A).PasteFromClipboard;
    5: TCustomEdit(A).SelectAll;
  end;
  Result := True;
end;

procedure TItem.Click(Sender: TObject);
begin
  if (Kind = kMenuItem) and EditedHere(TMenuItem(C)) then Exit;
  Push(Id, Ord(eClick));
end;

procedure TItem.DblClick(Sender: TObject);
begin
  Push(Id, Ord(eDblClick));
end;

procedure RepageLater(F: TForm); forward;

procedure TItem.Change(Sender: TObject);
begin
  if Kind = kSpinEdit then
  begin
    { the LCL tells of the text and of the value it is: once is enough }
    if (TSpinEdit(C).Value = Last) and not Setting then Exit;
    Last := TSpinEdit(C).Value;
  end;
  if Kind = kPageControl then RepageLater(TForm(Win.C));    { see Repage }
  if Kind = kCodeEdit then PushOnce(Id, Ord(eChange)) else Push(Id, Ord(eChange));
end;

function IsChecked(T: TItem): Boolean; forward;
function BoxRect(K: TControl): TRect; forward;

{ a box ticked is a change and a click }
procedure TItem.Toggle(Sender: TObject);
begin
  Push(Id, Ord(eChange));
  if (Kind = kRadioButton) and not IsChecked(Self) then Exit;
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

{ What the program sets is not the user's: GTK 3 chooses the first row
  of rows put in a list, and the LCL called that the user's choice. }
procedure TItem.SelectionChange(Sender: TObject; User: Boolean);
begin
  if User and not Quiet then Push(Id, Ord(eSelection));
end;

procedure TItem.SelectCell(Sender: TObject; ACol, ARow: Integer);
begin
  if Shown then Push(Id, Ord(eSelection));
end;

procedure TItem.Enter(Sender: TObject);
begin
  Push(Id, Ord(eEnter));
  if BootField and (Control.Parent <> nil) then Control.Parent.Invalidate;   { its ring }
end;

procedure TItem.Leave(Sender: TObject);
begin
  {$IFDEF CODEEDIT} if Kind = kCodeEdit then CodeExit(Sender); {$ENDIF}
  Push(Id, Ord(eExit));
  if BootField and (Control.Parent <> nil) then Control.Parent.Invalidate;
end;

procedure TItem.Down(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  { GTK tells of a second press twice: as a press, and then as a double
    one.  A page tells once, and so does Windows, whose double press
    comes in the place of the press: there it is kept. }
  {$IF DEFINED(LCLgtk2) or DEFINED(LCLgtk3)}
  if (ssDouble in Shift) or (ssTriple in Shift) or (ssQuad in Shift) then Exit;
  {$ENDIF}
  Push(Id, Ord(eMouseDown), X, Y, Ord(Button));
end;

procedure TItem.Move(Sender: TObject; Shift: TShiftState; X, Y: Integer);
begin
  Push(Id, Ord(eMouseMove), X, Y);
end;

{ a turn of the wheel: 1 away from the user, -1 towards, as Gui says }
procedure TItem.Wheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint; var Handled: Boolean);
begin
  if WheelDelta > 0 then Push(Id, Ord(eWheel), MousePos.X, MousePos.Y, 1)
  else Push(Id, Ord(eWheel), MousePos.X, MousePos.Y, -1);
  Handled := True;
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

{$IFDEF LCLgtk3}
constructor TStatusLine.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  Alignment := taLeftJustify;
  BorderWidth := 4;
end;

function TStatusLine.GetSimple: TCaption;
begin
  Result := Caption;
end;

procedure TStatusLine.SetSimple(const V: TCaption);
begin
  Caption := V;
end;
{$ENDIF}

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
{ a window of a group was made the active one: the others of the group
  come to the front too, without the keyboard, and it stays in front of
  them.  The IDE's floating layout is one group: Delphi's windows come up
  together, not one at a time from behind another program's. }
var
  Lifting: Boolean = False;

{ to the front, and nothing else: no keyboard.  The LCL's BringToFront
  presents a window on GTK 3, which gives it the keyboard, and the
  windows then took it from each other in turn (2026-12-30). }
procedure Lift(F: TForm);
{$IFDEF LCLgtk3}
var
  G: PGdkWindow;
{$ENDIF}
begin
  if not F.HandleAllocated then Exit;
  {$IF DEFINED(LCLwin32)}
  SetWindowPos(F.Handle, HWND_TOP, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE);
  {$ELSEIF DEFINED(LCLgtk3)}
  G := TGtk3Widget(F.Handle).Widget^.get_window;
  if G <> nil then G^.raise_;
  {$ELSEIF DEFINED(LCLcocoa)}
  NSView(F.Handle).window.orderFront(nil);      { as the LCL does: in front, not the key window }
  {$ELSE}
  F.BringToFront;
  {$ENDIF}
end;

procedure TItem.Activated(Sender: TObject);
var
  I: Integer;
  O: TItem;
begin
  if Lifting or not Together then Exit;
  Lifting := True;
  try
    for I := 0 to Items.Count - 1 do
    begin
      O := TItem(Items[I]);
      if (O <> nil) and (O <> Self) and O.Together and (O.C is TForm) and TForm(O.C).Visible then Lift(TForm(O.C));
    end;
    Lift(TForm(C));
  finally
    Lifting := False;
  end;
end;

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
var
  I: Integer;
begin
  if not Leaving then
  begin
    { the program is asked first, and closes it if it agrees }
    Action := caNone;
    PushOnce(Id, Ord(eCloseQuery));
    Exit;
  end;
  if Id = 0 then                { what runs beside ends with it }
    for I := 1 to Items.Count - 1 do
      if (Items[I] <> nil) and (TItem(Items[I]).Kind = kProcess) then FreeAndNil(TItem(Items[I]).C);
  Action := caHide;
  EndModal(Self);
  Push(Id, Ord(eClosed));
end;

{ dark: what M9_THEME says, dark or light, or else what the desktop does }
function DarkWanted(out Said: Boolean): Boolean;
var
  S, Got: string;
begin
  S := LowerCase(GetEnvironmentVariable('M9_THEME'));
  Said := (S = 'dark') or (S = 'light');
  Result := S = 'dark';
  if Said then Exit;
  {$IFDEF LCLgtk3}
  { GNOME's own setting; GTK 3 takes GTK_THEME by itself }
  if (GetEnvironmentVariable('GTK_THEME') = '') and
     RunCommand('gsettings', ['get', 'org.gnome.desktop.interface', 'color-scheme'], Got, [poNoConsole]) then
  begin
    Said := True;
    Result := Pos('dark', Got) > 0;
  end;
  {$ENDIF}
end;

{ The window and its controls in the light or the dark, as the desktop
  shows its own: GTK 3 is told, and Cocoa follows the system by itself
  unless M9_THEME says otherwise.  Windows' controls have no dark of their
  own, and stay light. }
{$IFDEF LCLgtk3}
function setenv(Name, Value: PChar; Overwrite: LongInt): LongInt; cdecl; external 'c';
{$ENDIF}

procedure Theme(Early: Boolean);
var
  Said, D: Boolean;
begin
  { GTK's before the widget set starts; Cocoa's once the LCL has made NSApp,
    which is nil before (M9_THEME was not heard on a Mac until 2026-12-31) }
  {$IFDEF LCLcocoa} if Early then Exit; {$ELSE} if not Early then Exit; {$ENDIF}
  D := DarkWanted(Said);
  if not Said then Exit;
  {$IFDEF LCLgtk3}
  { GTK reads GTK_THEME as it starts, and the LCL the colours then; one the
    user set is kept }
  if GetEnvironmentVariable('GTK_THEME') = '' then
    if D then setenv('GTK_THEME', 'Adwaita:dark', 1) else setenv('GTK_THEME', 'Adwaita', 1);
  {$ENDIF}
  {$IFDEF LCLcocoa}
  { by their names: Free Pascal 3.2.2's headers have no NSAppearanceNameDarkAqua
    (macOS 10.14), and the LCL names it so too (cocoaconst.pas) }
  if D then NSApp.setAppearance(NSAppearance.appearanceNamed(NSString.stringWithUTF8String('NSAppearanceNameDarkAqua')))
  else NSApp.setAppearance(NSAppearance.appearanceNamed(NSString.stringWithUTF8String('NSAppearanceNameAqua')));
  {$ENDIF}
end;

{ whether the desktop writes light on dark }
function Dark: Boolean;
var
  C: LongInt;
begin
  C := ColorToRGB(clWindow);
  Result := Red(C) + Green(C) + Blue(C) < 380;
end;

{ Bootstrap 5.3's body, light and dark: a window of Style = Bootstrap }
function BootBody: TColor;
begin
  if Dark then Result := RGBToColor(33, 37, 41) else Result := RGBToColor(255, 255, 255);
end;

procedure Rings(W: TWinControl; Cv: TCanvas); forward;
procedure StyleField(T: TItem); forward;

procedure TCard.Paint;
const
  Head = 32;
  Round = 12;                    { the corner's diameter: Bootstrap's radius .375rem, 6 pixels }
var
  Fill, Line, Cap, Ink: TColor;
  Y: Integer;
begin
  { Bootstrap's card: its background the body's, its border and its
    header's ground the body's colour over it, translucent (5.3's
    --bs-border-color-translucent and --bs-card-cap-bg), flattened }
  if Dark then
  begin
    Fill := RGBToColor(33, 37, 41); Line := RGBToColor(66, 70, 73);
    Cap := RGBToColor(39, 43, 47); Ink := RGBToColor(222, 226, 230);
  end
  else
  begin
    Fill := RGBToColor(255, 255, 255); Line := RGBToColor(210, 210, 211);
    Cap := RGBToColor(248, 248, 249); Ink := RGBToColor(33, 37, 41);
  end;
  { outside the corners: what it stands on }
  if Parent <> nil then Canvas.Brush.Color := Parent.GetRGBColorResolvingParent
  else Canvas.Brush.Color := clBtnFace;
  Canvas.FillRect(ClientRect);
  Canvas.Pen.Color := Line;
  Canvas.Brush.Color := Fill;
  Canvas.RoundRect(0, 0, Width, Height, Round, Round);
  if Caption <> '' then
  begin
    { the header's ground inside the border, rounded above, square below }
    Canvas.Pen.Color := Cap;
    Canvas.Brush.Color := Cap;
    Canvas.RoundRect(1, 1, Width - 1, Head, Round - 2, Round - 2);
    Canvas.FillRect(1, Head div 2, Width - 1, Head - 1);
    Canvas.Pen.Color := Line;
    Canvas.Line(0, Head - 1, Width, Head - 1);
    Canvas.Font.Assign(Font);
    Canvas.Font.Color := Ink;
    Canvas.Brush.Style := bsClear;
    Y := (Head - 1 - Canvas.TextHeight('Ag')) div 2;
    Canvas.TextOut(12, Y, Caption);
    Canvas.Brush.Style := bsSolid;
  end;
  Rings(Self, Canvas);
end;

{ a window of Style = Bootstrap paints its surface itself: GTK 3 draws no
  colour given to a form }
procedure TItem.Body(Sender: TObject);
begin
  with TForm(C).Canvas do
  begin
    Brush.Color := BootBody;
    FillRect(TForm(C).ClientRect);
  end;
  Rings(TForm(C), TForm(C).Canvas);
end;

{ Bootstrap 5.3's buttons: for each variant, from 1 (Primary) to 8 (Dark),
  the ground, border and text at rest, under the mouse and pressed, and
  the colour of its focus ring (docs/style-plan.md; held to Bootstrap's own
  page in test/bootcss.mjs, and the same values in web/gui.css) }
const
  BtnBg: array[1..8] of LongInt = ($0d6efd, $6c757d, $198754, $dc3545, $ffc107, $0dcaf0, $f8f9fa, $212529);
  BtnBorder: array[1..8] of LongInt = ($0d6efd, $6c757d, $198754, $dc3545, $ffc107, $0dcaf0, $f8f9fa, $212529);
  BtnHoverBg: array[1..8] of LongInt = ($0b5ed7, $5c636a, $157347, $bb2d3b, $ffca2c, $31d2f2, $d3d4d5, $424649);
  BtnHoverBorder: array[1..8] of LongInt = ($0a58ca, $565e64, $146c43, $b02a37, $ffc720, $25cff2, $c6c7c8, $373b3e);
  BtnActiveBg: array[1..8] of LongInt = ($0a58ca, $565e64, $146c43, $b02a37, $ffcd39, $3dd5f3, $c6c7c8, $4d5154);
  BtnActiveBorder: array[1..8] of LongInt = ($0a53be, $51585e, $13653f, $a52834, $ffc720, $25cff2, $babbbc, $373b3e);
  BtnFocus: array[1..8] of LongInt = ($3184fd, $828a91, $3c996e, $e15361, $d9a406, $0baccc, $d3d4d5, $424649);
  BtnDarkText: set of 1..8 = [5, 6, 7];      { warning, info and light have black text }

{ $rrggbb as the LCL's colour }
function Hex(V: LongInt): TColor;
begin
  Result := RGBToColor((V shr 16) and $FF, (V shr 8) and $FF, V and $FF);
end;

{ A over B, A taking the part P of 100 }
function Mix(A, B: TColor; P: Integer): TColor;
var
  X, Y: LongInt;
begin
  X := ColorToRGB(A); Y := ColorToRGB(B);
  Result := RGBToColor((Red(X) * P + Red(Y) * (100 - P)) div 100, (Green(X) * P + Green(Y) * (100 - P)) div 100,
                       (Blue(X) * P + Blue(Y) * (100 - P)) div 100);
end;

{ the ring's colour, over the body: a button's (its variant's
  focus-shadow-rgb at .5; an outlined one's the variant's own colour), a
  field's (rgba(13, 110, 253, .25)) }
function FocusRing(T: TItem): TColor;
var
  V: Integer;
begin
  Result := Mix(Hex($0d6efd), BootBody, 25);
  if (T = nil) or (T.Kind <> kButton) then Exit;
  V := T.Variant;
  if (V >= 1) and (V <= 8) then
    if T.Outline then Result := Mix(Hex(BtnBg[V]), BootBody, 50)
    else Result := Mix(Hex(BtnFocus[V]), BootBody, 50)
  else if V = 9 then Result := Mix(Hex($3184fd), BootBody, 50);
end;

constructor TBootButton.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  TabStop := True;
  ControlStyle := ControlStyle + [csClickEvents, csCaptureMouse] - [csDoubleClicks];
  FLook := TTimer.Create(Self);
  FLook.Enabled := False;
  FLook.Interval := 100;
  FLook.OnTimer := @Look;
end;

{ GTK tells no leave when the mouse goes on to a panel or the window's own
  ground, only on to another control: so while it is under the mouse it
  looks where the mouse is }
procedure TBootButton.Look(Sender: TObject);
begin
  if not HandleAllocated or not PtInRect(ClientRect, ScreenToClient(Mouse.CursorPos)) then
  begin
    FLook.Enabled := False;
    FOver := False;
    Invalidate;
  end;
end;

procedure TBootButton.ExecuteDefaultAction;
begin
  if Enabled then Click;
end;

procedure TBootButton.ExecuteCancelAction;
begin
  if Enabled then Click;
end;

procedure TBootButton.Paint;
var
  Round: Integer;
  V: Integer;
  Body, Fill, Line, Ink, Ring: TColor;
  Pressed, Hover, Outline: Boolean;
  R: TRect;
  TS: TTextStyle;
begin
  V := 0; Outline := False;
  if Item <> nil then begin V := Item.Variant; Outline := Item.Outline; end;
  Round := 12;                                 { .btn's radius, 6 pixels; -sm 4, -lg 8 }
  if (Item <> nil) and (Item.Size = 1) then Round := 8;
  if (Item <> nil) and (Item.Size = 2) then Round := 16;
  Body := BootBody;
  { pressed from the press alone: GTK tells no enter for the first move
    after the window came, and so no leave after it }
  Pressed := FDown;
  Hover := FOver and not Pressed;
  if (V >= 1) and (V <= 8) then
  begin
    if Outline then
    begin
      Line := Hex(BtnBg[V]);
      if Pressed or Hover then Fill := Hex(BtnBg[V]) else Fill := Body;
      if Pressed or Hover then
        if V in BtnDarkText then Ink := clBlack else Ink := clWhite
      else Ink := Hex(BtnBg[V]);
    end
    else
    begin
      if Pressed then begin Fill := Hex(BtnActiveBg[V]); Line := Hex(BtnActiveBorder[V]); end
      else if Hover then begin Fill := Hex(BtnHoverBg[V]); Line := Hex(BtnHoverBorder[V]); end
      else begin Fill := Hex(BtnBg[V]); Line := Hex(BtnBorder[V]); end;
      if V in BtnDarkText then Ink := clBlack else Ink := clWhite;
    end;
    Ring := Mix(Hex(BtnFocus[V]), Body, 50);
  end
  else if V = 9 then
  begin                                        { Link: the link's colour, underlined }
    Fill := Body; Line := Body;
    if Dark then if Hover or Pressed then Ink := Hex($8bb9fe) else Ink := Hex($6ea8fe)
    else if Hover or Pressed then Ink := Hex($0a58ca) else Ink := Hex($0d6efd);
    Ring := Mix(Hex($3184fd), Body, 50);
  end
  else
  begin                                        { no variant: the body, a field's border }
    if Dark then begin Line := Hex($495057); Ink := Hex($dee2e6); end
    else begin Line := Hex($dee2e6); Ink := Hex($212529); end;
    if Pressed or Hover then Fill := Mix(Ink, Body, 8) else Fill := Body;
    Ring := Mix(Hex($0d6efd), Body, 25);
  end;
  if not Enabled then                          { Bootstrap's .65 opacity, over the body }
  begin
    Fill := Mix(Fill, Body, 65); Line := Mix(Line, Body, 65); Ink := Mix(Ink, Body, 65);
  end;
  if Parent <> nil then Canvas.Brush.Color := Parent.GetRGBColorResolvingParent else Canvas.Brush.Color := Body;
  Canvas.FillRect(ClientRect);
  Canvas.Pen.Color := Line;
  Canvas.Brush.Color := Fill;
  Canvas.RoundRect(0, 0, Width, Height, Round, Round);
  { the ring is outside, the container's to paint (Rings) }
  Canvas.Font.Assign(Font);
  Canvas.Font.Color := Ink;
  Canvas.Font.Underline := V = 9;
  TS := Canvas.TextStyle;
  TS.Alignment := taCenter; TS.Layout := tlCenter; TS.SingleLine := True;
  TS.ShowPrefix := True; TS.Clipping := True; TS.Opaque := False;
  R := ClientRect;
  Canvas.Brush.Style := bsClear;
  Canvas.TextRect(R, 0, 0, Caption, TS);
  Canvas.Brush.Style := bsSolid;
end;

procedure TBootButton.TextChanged;
begin
  inherited TextChanged;
  Invalidate;
end;

procedure TBootButton.EnabledChanged;
begin
  inherited EnabledChanged;
  Invalidate;
end;

procedure TBootButton.MouseEnter;
begin
  inherited MouseEnter;
  FOver := True; FLook.Enabled := True; Invalidate;
end;

procedure TBootButton.MouseLeave;
begin
  inherited MouseLeave;
  FOver := False; FLook.Enabled := False; Invalidate;
end;

procedure TBootButton.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbLeft then
  begin
    FDown := True;
    if CanFocus then SetFocus;
    Invalidate;
  end;
  inherited MouseDown(Button, Shift, X, Y);
end;

procedure TBootButton.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if Button = mbLeft then begin FDown := False; Invalidate; end;
  inherited MouseUp(Button, Shift, X, Y);
end;

procedure TBootButton.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if (Key = VK_SPACE) and (Shift = []) then begin FKey := True; FDown := True; Invalidate; end;
end;

procedure TBootButton.KeyUp(var Key: Word; Shift: TShiftState);
begin
  inherited KeyUp(Key, Shift);
  if (Key = VK_SPACE) and FKey then
  begin
    FKey := False; FDown := False; Invalidate;
    if Enabled then Click;
  end;
end;

{ with the keyboard, Enter presses it, as a native button's (TCustomButton) }
procedure TBootButton.DoEnter;
var
  F: TCustomForm;
begin
  inherited DoEnter;
  F := GetParentForm(Self);
  if F <> nil then F.ActiveDefaultControl := Self;
  Invalidate;
  if Parent <> nil then Parent.Invalidate;     { its ring }
end;

procedure TBootButton.DoExit;
var
  F: TCustomForm;
begin
  inherited DoExit;
  F := GetParentForm(Self);
  if (F <> nil) and (F.ActiveDefaultControl = Self) then F.ActiveDefaultControl := nil;
  FKey := False; FDown := False;
  Invalidate;
  if Parent <> nil then Parent.Invalidate;     { its ring }
end;

constructor TBootProgress.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FMax := 100;
end;

procedure TBootProgress.SetMin(V: Integer); begin FMin := V; Invalidate; end;
procedure TBootProgress.SetMax(V: Integer); begin FMax := V; Invalidate; end;
procedure TBootProgress.SetPosition(V: Integer); begin FPosition := V; Invalidate; end;

{ .progress: the track Bootstrap's secondary ground, the bar its primary,
  both rounded 6 pixels }
procedure TBootProgress.Paint;
var
  W, P: Integer;
  Track: TColor;
begin
  if Dark then Track := Hex($343a40) else Track := Hex($e9ecef);
  if Parent <> nil then Canvas.Brush.Color := Parent.GetRGBColorResolvingParent else Canvas.Brush.Color := BootBody;
  Canvas.FillRect(ClientRect);
  Canvas.Pen.Color := Track; Canvas.Brush.Color := Track;
  Canvas.RoundRect(0, 0, Width, Height, 12, 12);
  P := Math.Min(Math.Max(FPosition, FMin), FMax);
  if FMax > FMin then W := (P - FMin) * Width div (FMax - FMin) else W := 0;
  if W > 0 then
  begin
    { the bar: square at its end, as Bootstrap's is inside the round track }
    Canvas.Pen.Color := Hex($0d6efd); Canvas.Brush.Color := Hex($0d6efd);
    Canvas.ClipRect := Rect(0, 0, W, Height); Canvas.Clipping := True;
    Canvas.RoundRect(0, 0, Width, Height, 12, 12);
    Canvas.Clipping := False;
  end;
end;

const
  TabPad = 12;                   { .nav-link's padding, at our 13 pixel text }

{ where the strip is: over the page control's own row of tabs }
procedure TBootTabs.Place;
var
  H: Integer;
  R: TRect;
begin
  if (Pages = nil) or (Pages.Parent = nil) then Exit;
  if Parent <> Pages.Parent then Parent := Pages.Parent;
  { down to where the shown page's inside begins: all of the system's
    row of tabs, with its marks under the active one, and the line above
    the page, which the strip draws itself }
  H := 28;
  if Pages.HandleAllocated and (Pages.ActivePage <> nil) and Pages.ActivePage.HandleAllocated then
    H := Pages.ActivePage.ClientToParent(Point(0, 0), Pages).Y
  else if Pages.HandleAllocated and (Pages.PageCount > 0) then
  begin
    R := Pages.TabRect(0);
    if R.Bottom > 4 then H := R.Bottom + 1;
  end;
  if H < 8 then H := 28;
  SetBounds(Pages.Left, Pages.Top, Pages.Width, H);
  Visible := Pages.Visible;
  BringToFront;
end;

{ the tab at X, -1 none }
function TBootTabs.TabAt(X: Integer): Integer;
var
  I, L: Integer;
begin
  Result := -1;
  if Pages = nil then Exit;
  Canvas.Font.Assign(Font);
  L := 0;
  for I := 0 to Pages.PageCount - 1 do
  begin
    if (X >= L) and (X < L + Canvas.TextWidth(Pages.Pages[I].Caption) + 2 * TabPad) then Exit(I);
    L := L + Canvas.TextWidth(Pages.Pages[I].Caption) + 2 * TabPad;
  end;
end;

procedure TBootTabs.Paint;
var
  I, L, W, Y: Integer;
  Body, Line, Hover, Link, LinkHover, Strong: TColor;
begin
  if Pages = nil then Exit;
  Body := BootBody;
  if Dark then
  begin
    Line := Hex($495057); Hover := Hex($343a40); Link := Hex($6ea8fe); LinkHover := Hex($8bb9fe); Strong := clWhite;
  end
  else
  begin
    Line := Hex($dee2e6); Hover := Hex($e9ecef); Link := Hex($0d6efd); LinkHover := Hex($0a58ca); Strong := clBlack;
  end;
  Canvas.Brush.Color := Body;
  Canvas.FillRect(ClientRect);
  Canvas.Pen.Color := Line;
  Canvas.Line(0, Height - 1, Width, Height - 1);
  Canvas.Font.Assign(Font);
  Y := (Height - Canvas.TextHeight('Ag')) div 2;
  L := 0;
  for I := 0 to Pages.PageCount - 1 do
  begin
    W := Canvas.TextWidth(Pages.Pages[I].Caption) + 2 * TabPad;
    if Pages.Pages[I] = Pages.ActivePage then
    begin                                      { the active tab: bordered, open below }
      Canvas.Pen.Color := Line; Canvas.Brush.Color := Body;
      Canvas.RoundRect(L, 0, L + W, Height + 12, 12, 12);
      Canvas.Font.Color := Strong;
    end
    else if I = Over then
    begin                                      { under the mouse: a light border }
      Canvas.Pen.Color := Hover; Canvas.Brush.Color := Body;
      Canvas.RoundRect(L, 0, L + W, Height + 12, 12, 12);
      Canvas.Pen.Color := Line; Canvas.Line(L, Height - 1, L + W, Height - 1);
      Canvas.Font.Color := LinkHover;
    end
    else Canvas.Font.Color := Link;
    Canvas.Brush.Style := bsClear;
    Canvas.TextOut(L + TabPad, Y, Pages.Pages[I].Caption);
    Canvas.Brush.Style := bsSolid;
    L := L + W;
  end;
end;

procedure TBootTabs.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  K: Integer;
begin
  inherited MouseDown(Button, Shift, X, Y);
  if Button <> mbLeft then Exit;
  K := TabAt(X);
  if (K < 0) or (Pages.Pages[K] = Pages.ActivePage) then Exit;
  Pages.ActivePage := Pages.Pages[K];        { which sends no Change of itself }
  Invalidate;
  if Item <> nil then Item.Change(Pages);
end;

procedure TBootTabs.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  K: Integer;
begin
  inherited MouseMove(Shift, X, Y);
  K := TabAt(X);
  if K <> Over then begin Over := K; Invalidate; end;
end;

procedure TBootTabs.MouseLeave;
begin
  inherited MouseLeave;
  Over := -1; Invalidate;
end;

{ a page control of a Bootstrap window moved: its strip goes with it }
procedure TItem.Bounded(Sender: TObject);
begin
  if Strip = nil then
  begin
    Strip := TBootTabs.Create(C);
    Strip.Pages := TPageControl(C);
    Strip.Item := Self;
    Strip.Over := -1;
  end;
  Strip.Place;
end;

{ Bootstrap 5.3's alerts, Primary .. Dark: the text, the ground, the
  border (--bs-*-text-emphasis, -bg-subtle, -border-subtle), light and dark }
const
  AlertInk: array[Boolean, 1..8] of LongInt = (($052c65, $2b2f32, $0a3622, $58151c, $664d03, $055160, $495057, $495057),
                                                ($6ea8fe, $a7acb1, $75b798, $ea868f, $ffda6a, $6edff6, $f8f9fa, $dee2e6));
  AlertBg: array[Boolean, 1..8] of LongInt = (($cfe2ff, $e2e3e5, $d1e7dd, $f8d7da, $fff3cd, $cff4fc, $fcfcfd, $ced4da),
                                               ($031633, $161719, $051b11, $2c0b0e, $332701, $032830, $343a40, $1a1d20));
  AlertLine: array[Boolean, 1..8] of LongInt = (($9ec5fe, $c4c8cb, $a3cfbb, $f1aeb5, $ffe69c, $9eeaf9, $e9ecef, $adb5bd),
                                                 ($084298, $41464b, $0f5132, $842029, $997404, $087990, $495057, $343a40));
  CloseW = 40;                   { the close button's width at the alert's right }

{ the variant of an Alert or a Badge, 1 .. 8; none is Secondary's }
function Shade(T: TItem): Integer;
begin
  Result := 2;
  if (T <> nil) and (T.Variant >= 1) and (T.Variant <= 8) then Result := T.Variant;
end;

constructor TBootAlert.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone; BevelInner := bvNone;
end;

procedure TBootAlert.Paint;
var
  V, Y, X: Integer;
  D: Boolean;
  TS: TTextStyle;
  R: TRect;
begin
  V := Shade(Item); D := Dark;
  if Parent <> nil then Canvas.Brush.Color := Parent.GetRGBColorResolvingParent else Canvas.Brush.Color := BootBody;
  Canvas.FillRect(ClientRect);
  Canvas.Pen.Color := Hex(AlertLine[D, V]); Canvas.Brush.Color := Hex(AlertBg[D, V]);
  Canvas.RoundRect(0, 0, Width, Height, 12, 12);
  Canvas.Font.Assign(Font);
  Canvas.Font.Color := Hex(AlertInk[D, V]);
  Canvas.Brush.Style := bsClear;
  TS := Canvas.TextStyle;
  TS.Alignment := taLeftJustify; TS.Layout := tlCenter; TS.SingleLine := True; TS.Clipping := True; TS.Opaque := False;
  R := Rect(16, 0, Width - 16, Height);
  if (Item <> nil) and Item.Dismiss then R.Right := Width - CloseW;
  Canvas.TextRect(R, R.Left, 0, Caption, TS);
  if (Item <> nil) and Item.Dismiss then
  begin                                        { the close button: an x, in the text's colour at half }
    Canvas.Pen.Color := Mix(Hex(AlertInk[D, V]), Hex(AlertBg[D, V]), 50);
    Canvas.Pen.Width := 2;
    X := Width - CloseW div 2; Y := Height div 2;
    Canvas.Line(X - 5, Y - 5, X + 5, Y + 5);
    Canvas.Line(X + 5, Y - 5, X - 5, Y + 5);
    Canvas.Pen.Width := 1;
  end;
  Canvas.Brush.Style := bsSolid;
end;

procedure TBootAlert.TextChanged;
begin
  inherited TextChanged;
  Invalidate;
end;

procedure TBootAlert.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited MouseUp(Button, Shift, X, Y);
  if (Button = mbLeft) and (Item <> nil) and Item.Dismiss and (X >= Width - CloseW) and (X < Width) and (Y >= 0) and (Y < Height) then
    Push(Item.Id, Ord(eClosed));
end;

procedure TBootBadge.Paint;
var
  V: Integer;
  TS: TTextStyle;
  R: TRect;
begin
  V := Shade(Item);
  if Parent <> nil then Canvas.Brush.Color := Parent.GetRGBColorResolvingParent else Canvas.Brush.Color := BootBody;
  Canvas.FillRect(ClientRect);
  Canvas.Pen.Color := Hex(BtnBg[V]); Canvas.Brush.Color := Hex(BtnBg[V]);
  Canvas.RoundRect(0, 0, Width, Height, 12, 12);
  Canvas.Font.Assign(Font);
  Canvas.Font.Style := [fsBold];
  Canvas.Font.Height := -MulDiv(Abs(Canvas.Font.Height) + Ord(Canvas.Font.Height = 0) * 13, 3, 4);
  if V in BtnDarkText then Canvas.Font.Color := clBlack else Canvas.Font.Color := clWhite;
  Canvas.Brush.Style := bsClear;
  TS := Canvas.TextStyle;
  TS.Alignment := taCenter; TS.Layout := tlCenter; TS.SingleLine := True; TS.Clipping := True; TS.Opaque := False;
  R := ClientRect;
  Canvas.TextRect(R, 0, 0, Caption, TS);
  Canvas.Brush.Style := bsSolid;
end;

procedure TBootBadge.TextChanged;
begin
  inherited TextChanged;
  Invalidate;
end;

{ .navbar.bg-body-tertiary: its ground, and its links at rest, under the
  mouse and active (rgba of the emphasis colour at .65, .8 and 1, flattened) }
function NavBg: TColor;
begin
  if Dark then Result := Hex($2b3035) else Result := Hex($f8f9fa);
end;

{ the navbar's ground: GTK 3 draws no colour given to the bar }
procedure TItem.NavPaint(Sender: TObject);
begin
  with TToolBar(C).Canvas do
  begin
    Brush.Color := NavBg;
    FillRect(TToolBar(C).ClientRect);
  end;
end;

procedure TItem.NavButton(Sender: TToolButton; State: Integer);
var
  Ink: TColor;
  TS: TTextStyle;
  R: TRect;
begin
  with Sender.Canvas do
  begin
    Brush.Color := NavBg;
    FillRect(Sender.ClientRect);
    if Sender.Style = tbsDivider then
    begin
      if Dark then Pen.Color := Hex($495057) else Pen.Color := Hex($dee2e6);
      Line(Sender.Width div 2, 4, Sender.Width div 2, Sender.Height - 4);
      Exit;
    end;
    if Sender.Down or (State = 3) then
      if Dark then Ink := clWhite else Ink := clBlack
    else if State = 2 then
      if Dark then Ink := Hex($d5d6d7) else Ink := Hex($323232)
    else
      if Dark then Ink := Hex($b5b7b8) else Ink := Hex($575758);
    if not Sender.Enabled then Ink := Mix(Ink, NavBg, 40);
    Font.Assign(Sender.Font);
    Font.Color := Ink;
    Brush.Style := bsClear;
    TS := TextStyle;
    TS.Alignment := taCenter; TS.Layout := tlCenter; TS.SingleLine := True; TS.ShowPrefix := True; TS.Opaque := False;
    R := Sender.ClientRect;
    TextRect(R, 0, 0, Sender.Caption, TS);
    Brush.Style := bsSolid;
  end;
end;

function Radius(T: TItem): Integer;            { a diameter: .375rem, -sm .25, -lg .5 }
begin
  Result := 12;
  if (T <> nil) and (T.Size = 1) then Result := 8;
  if (T <> nil) and (T.Size = 2) then Result := 16;
end;

{ a control where Gui says }
procedure Put(T: TItem; X, Y, W, H: Integer);
begin
  T.Control.SetBounds(X, Y, W, H);
end;

{$IFDEF LCLgtk3}
var
  BootCss: PGtkCssProvider = nil;
  BootCssDark: Boolean;

{ .form-control's look for the system's own text fields of a Bootstrap
  window, by GTK's style sheet: GTK 3 keeps an entry's border whatever the
  LCL asks, so the border is made Bootstrap's (the ring is the container's) }
procedure LoadBootCss;
var
  S: string;
begin
  if Dark then
    S := 'entry.m9boot, scrolledwindow.m9boot { border: 1px solid #495057; border-radius: 6px; box-shadow: none; outline: none;'
       + ' background-image: none; background-color: #212529; color: #dee2e6; } entry.m9boot { padding: 0 6px; min-height: 0; }'
       + ' entry.m9boot:focus { border-color: #86b7fe; box-shadow: none; outline: none; }'
       + ' notebook.m9boot, notebook.m9boot > stack, notebook.m9boot > header { border-width: 0; box-shadow: none; background-color: #212529; }'
  else
    S := 'entry.m9boot, scrolledwindow.m9boot { border: 1px solid #dee2e6; border-radius: 6px; box-shadow: none; outline: none;'
       + ' background-image: none; background-color: #ffffff; color: #212529; } entry.m9boot { padding: 0 6px; min-height: 0; }'
       + ' entry.m9boot:focus { border-color: #86b7fe; box-shadow: none; outline: none; }'
       + ' notebook.m9boot, notebook.m9boot > stack, notebook.m9boot > header { border-width: 0; box-shadow: none; background-color: #ffffff; }';
  if BootCss = nil then
  begin
    BootCss := gtk_css_provider_new;
    gtk_style_context_add_provider_for_screen(gdk_screen_get_default, PGtkStyleProvider(BootCss), 800);
  end;
  gtk_css_provider_load_from_data(BootCss, PChar(S), -1, nil);
  BootCssDark := Dark;
end;
{$ENDIF}

{$IFDEF LCLcocoa}
{ an Edit on a Mac, once it stands in its window, and again when the desktop
  turns light or dark: a frame of its own, drawn by Core Animation on the
  field's layer.  Lazarus 4.8's NSTextField shows neither border nor
  background on macOS 26, so an empty Edit was not seen at all, in the dark
  nor in the light (the installer's m9c field, 2026-12-31; test/macedit.sh).
  The grey is one of each look, as Free Pascal 3.2.2 has no separatorColor }
procedure MacField(T: TItem);
var
  V: NSView;
  C: CGColorRef;
begin
  TWinControl(T.Control).HandleNeeded;
  V := NSView(TWinControl(T.Control).Handle);
  V.setWantsLayer(True);
  if Dark then C := CGColorCreateGenericGray(0.45, 1) else C := CGColorCreateGenericGray(0.72, 1);
  V.layer.setBorderColor(C);
  CGColorRelease(C);
  V.layer.setBorderWidth(1);
  V.layer.setCornerRadius(4);
end;

{ the frame on every Edit that has lost it, or on all of them (All): the LCL
  makes a field's layer anew as its window is shown, and the frame put on
  before is gone }
procedure MacFields(All: Boolean);
var
  I: Integer;
  T: TItem;
  V: NSView;
begin
  for I := 0 to Items.Count - 1 do
  begin
    T := TItem(Items[I]);
    if (T = nil) or (T.Kind <> kEdit) or T.BootField or (T.Control = nil) or not TWinControl(T.Control).HandleAllocated then Continue;
    V := NSView(TWinControl(T.Control).Handle);
    if All or (V.layer = nil) or (V.layer.borderWidth < 1) then MacField(T);
  end;
end;
{$ENDIF}

{ a field of a Bootstrap window, once it stands in its window }
procedure StyleField(T: TItem);
begin
  {$IFDEF LCLgtk3}
  if (BootCss = nil) or (BootCssDark <> Dark) then LoadBootCss;
  TWinControl(T.Control).HandleNeeded;
  TGtk3Widget(TWinControl(T.Control).Handle).Widget^.get_style_context^.add_class('m9boot');
  {$ENDIF}
end;

{ Bootstrap's focus ring, outside a drawn button or a field that has the
  keyboard: a container paints it under its children, as a browser paints
  box-shadow (0 0 0 .25rem).  Where the field has no border of the system's
  (not GTK 3, which takes its style sheet) the container draws
  .form-control's border too, just outside it. }
procedure Rings(W: TWinControl; Cv: TCanvas);
var
  I, D: Integer;
  K: TControl;
  T: TItem;
  Ring: TColor;
  On: Boolean;
begin
  for I := 0 to W.ControlCount - 1 do
  begin
    K := W.Controls[I];
    T := nil; On := False;
    if (K is TBootCheck) and TBootCheck(K).Focused and K.Visible then
    begin                                      { around its box }
      Ring := Mix(Hex($0d6efd), BootBody, 25);
      Cv.Pen.Color := Ring; Cv.Brush.Color := Ring;
      if TBootCheck(K).Radio then
        Cv.Ellipse(K.Left + BoxRect(K).Left - 4, K.Top + BoxRect(K).Top - 4, K.Left + BoxRect(K).Right + 4, K.Top + BoxRect(K).Bottom + 4)
      else Cv.RoundRect(K.Left + BoxRect(K).Left - 4, K.Top + BoxRect(K).Top - 4, K.Left + BoxRect(K).Right + 4, K.Top + BoxRect(K).Bottom + 4, 14, 14);
      Continue;
    end;
    if K is TBootButton then begin T := TBootButton(K).Item; On := TBootButton(K).Focused; end
    else if (K.Tag <> 0) and (TObject(K.Tag) is TItem) and TItem(K.Tag).BootField then
    begin
      T := TItem(K.Tag);
      On := (K is TWinControl) and TWinControl(K).Focused;
      {$IFNDEF LCLgtk3}
      if K.Visible then
      begin
        if On then Cv.Pen.Color := Hex($86b7fe) else if Dark then Cv.Pen.Color := Hex($495057) else Cv.Pen.Color := Hex($dee2e6);
        Cv.Brush.Color := BootBody;
        Cv.RoundRect(K.Left - 1, K.Top - 1, K.Left + K.Width + 1, K.Top + K.Height + 1, Radius(T), Radius(T));
      end;
      {$ENDIF}
    end;
    if not On or not K.Visible then Continue;
    Ring := FocusRing(T);
    D := Radius(T) + 8;
    Cv.Pen.Color := Ring; Cv.Brush.Color := Ring;
    Cv.RoundRect(K.Left - 4, K.Top - 4, K.Left + K.Width + 4, K.Top + K.Height + 4, D, D);
  end;
end;

{ a panel of a Bootstrap window paints the rings of what stands in it }
procedure TItem.PanelRings(Sender: TObject);
begin
  Rings(TPanel(C), TPanel(C).Canvas);
end;

{$IFDEF LCLwin32}
procedure TBootSheet.WMPaint(var Message: TLMPaint);
var
  Cv: TControlCanvas;
begin
  inherited WMPaint(Message);
  Cv := TControlCanvas.Create;
  try
    Cv.Control := Self;
    Rings(Self, Cv);
  finally
    Cv.Free;
  end;
end;
{$ENDIF}

const
  BoxSize = 13;                  { .form-check-input: 1em of our 13 pixels }

procedure TM9ColorButton.ShowColorDialog;
{$IFDEF LCLgtk3}
var
  D: PGtkWidget;
  C: TGdkRGBA;
  V: TColor;
begin
  D := PGtkWidget(gtk_color_chooser_dialog_new('Select color', nil));
  V := ColorToRGB(ButtonColor);
  C.red := Red(V) / 255; C.green := Green(V) / 255; C.blue := Blue(V) / 255; C.alpha := 1;
  gtk_color_chooser_set_rgba(PGtkColorChooser(D), @C);
  if gtk_dialog_run(PGtkDialog(D)) = Ord(GTK_RESPONSE_OK) then
  begin
    gtk_color_chooser_get_rgba(PGtkColorChooser(D), @C);
    ButtonColor := RGBToColor(Round(C.red * 255), Round(C.green * 255), Round(C.blue * 255));
  end;
  gtk_widget_destroy(D);
end;
{$ELSE}
begin
  inherited ShowColorDialog;
end;
{$ENDIF}

constructor TBootCheck.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  TabStop := True;
  ControlStyle := ControlStyle + [csClickEvents, csCaptureMouse] - [csDoubleClicks];
end;

procedure TBootCheck.SetChecked(V: Boolean);
var
  I: Integer;
begin
  if V = FChecked then Exit;
  FChecked := V;
  Invalidate;
  if V and Radio and (Parent <> nil) then
    for I := 0 to Parent.ControlCount - 1 do
      if (Parent.Controls[I] <> Self) and (Parent.Controls[I] is TBootCheck) and TBootCheck(Parent.Controls[I]).Radio then
        TBootCheck(Parent.Controls[I]).Checked := False;
  if Assigned(OnChange) then OnChange(Self);
end;

procedure TBootCheck.Click;
begin
  if Radio then Checked := True else Checked := not Checked;
  inherited Click;
end;

{ GTK 3 draws Bootstrap's own check box on a tab page faint, and not
  again when it is ticked (2026-12-27): there it is the system's own }
function OnPageGtk3(P: TItem): Boolean;
var
  W: TWinControl;
begin
  Result := False;
  {$IFDEF LCLgtk3}
  if (P = nil) or not (P.C is TWinControl) then Exit;
  W := TWinControl(P.C);
  while W <> nil do
  begin
    if W is TTabSheet then Exit(True);
    W := W.Parent;
  end;
  {$ENDIF}
end;

{ where its box is, in it: at its left, in the middle of its height }
function BoxRect(K: TControl): TRect;
begin
  Result := Rect(0, (K.Height - BoxSize) div 2, BoxSize, (K.Height - BoxSize) div 2 + BoxSize);
end;

procedure TBootCheck.Paint;
var
  R: TRect;
  On: TColor;
  C, Y: Integer;
begin
  if Parent <> nil then Canvas.Brush.Color := Parent.GetRGBColorResolvingParent else Canvas.Brush.Color := BootBody;
  Canvas.FillRect(ClientRect);
  R := BoxRect(Self);
  On := Hex($0d6efd);
  if FChecked then begin Canvas.Pen.Color := On; Canvas.Brush.Color := On; end
  else
  begin
    if Focused then Canvas.Pen.Color := Hex($86b7fe) else if Dark then Canvas.Pen.Color := Hex($495057) else Canvas.Pen.Color := Hex($dee2e6);
    Canvas.Brush.Color := BootBody;
  end;
  if Radio then Canvas.Ellipse(R) else Canvas.RoundRect(R, 6, 6);
  if FChecked then
  begin
    Canvas.Pen.Color := clWhite; Canvas.Brush.Color := clWhite;
    if Radio then
    begin                                      { the dot: half the circle }
      C := R.Left + BoxSize div 2; Y := R.Top + BoxSize div 2;
      Canvas.Ellipse(C - 3, Y - 3, C + 4, Y + 4);
    end
    else
    begin                                      { the tick, as Bootstrap's: m6 10 3 3 6-6 in 20 }
      Canvas.Pen.Width := 2;
      Canvas.Line(R.Left + 4, R.Top + 6, R.Left + 6, R.Top + 9);
      Canvas.Line(R.Left + 6, R.Top + 9, R.Left + 10, R.Top + 4);
      Canvas.Pen.Width := 1;
    end;
  end;
  Canvas.Font.Assign(Font);
  if Dark then Canvas.Font.Color := Hex($dee2e6) else Canvas.Font.Color := Hex($212529);
  Canvas.Brush.Style := bsClear;
  Canvas.TextOut(BoxSize + 5, (Height - Canvas.TextHeight('Ag')) div 2, Caption);
  Canvas.Brush.Style := bsSolid;
end;

procedure TBootCheck.TextChanged;
begin
  inherited TextChanged;
  Invalidate;
end;

procedure TBootCheck.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited KeyDown(Key, Shift);
  if (Key = VK_SPACE) and (Shift = []) then FKey := True;
end;

procedure TBootCheck.KeyUp(var Key: Word; Shift: TShiftState);
begin
  inherited KeyUp(Key, Shift);
  if (Key = VK_SPACE) and FKey then begin FKey := False; Click; end;
end;

procedure TBootCheck.DoEnter;
begin
  inherited DoEnter;
  Invalidate;
  if Parent <> nil then Parent.Invalidate;     { its ring }
end;

procedure TBootCheck.DoExit;
begin
  inherited DoExit;
  FKey := False;
  Invalidate;
  if Parent <> nil then Parent.Invalidate;
end;

{ a check box's or a radio button's state, drawn or the system's }
function IsChecked(T: TItem): Boolean;
begin
  if T.C is TBootCheck then Result := TBootCheck(T.C).Checked
  else if T.Kind = kCheckBox then Result := TCheckBox(T.C).Checked
  else Result := TRadioButton(T.C).Checked;
end;

constructor TCard.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  BevelInner := bvNone;
end;

procedure TCard.TextChanged;
begin
  inherited TextChanged;
  Invalidate;
end;

procedure TWatch.Tick(Sender: TObject);
var
  D: Boolean;
  I: Integer;
  T: TItem;
begin
  D := Dark;
  {$IFDEF LCLcocoa} MacFields(False); {$ENDIF}
  for I := 0 to Items.Count - 1 do
  begin
    T := TItem(Items[I]);
    if (T <> nil) and T.GtkStyled and (T.Control <> nil) and TWinControl(T.Control).HandleAllocated then StyleField(T);
  end;
  if D = WasDark then Exit;
  WasDark := D;
  for I := 0 to Items.Count - 1 do
  begin
    T := TItem(Items[I]);
    if (T <> nil) and (T.Kind in [kPaintBox, kChart, kMapChart, kPlotChart]) then PushOnce(T.Id, Ord(ePaint));
    if (T <> nil) and (T.Kind = kCard) then TCard(T.C).Invalidate;
    {$IFDEF CODEEDIT} if (T <> nil) and (T.Kind = kCodeEdit) then TInk(TSynEdit(T.C).Highlighter).Colour(TSynEdit(T.C)); {$ENDIF}
    {$IFDEF LCLgtk3} if (T <> nil) and T.GtkStyled and (BootCss <> nil) and (BootCssDark <> D) then LoadBootCss; {$ENDIF}
    if (T <> nil) and (T.Kind = kWindow) and T.Boot then TForm(T.C).Color := BootBody;
  end;
  {$IFDEF LCLcocoa} MacFields(True); {$ENDIF}
  if Form <> nil then Form.Invalidate;
end;

{ A popup menu over a tab is about that tab: it is turned to first, as the
  user would, and the program hears the Change }
procedure TItem.TabPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
var
  K: Integer;
begin
  K := TPageControl(C).IndexOfTabAt(MousePos);
  if (K >= 0) and (K <> TPageControl(C).ActivePageIndex) then
  begin
    TPageControl(C).ActivePageIndex := K;
    Push(Id, Ord(eChange));
  end;
end;

procedure TItem.TreePopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
var
  N: TTreeNode;
begin
  N := TTreeView(C).GetNodeAt(MousePos.X, MousePos.Y);
  if (N <> nil) and (N <> TTreeView(C).Selected) then TTreeView(C).Selected := N;
end;

{ the key as a short cut is written; Shift alone is no key }
procedure TItem.KeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  {$IFDEF CODEEDIT} if Kind = kCodeEdit then CodeKey(Sender, Key, Shift); {$ENDIF}
  if Key in [VK_UNKNOWN, VK_SHIFT, VK_CONTROL, VK_MENU, VK_LWIN, VK_RWIN, VK_LSHIFT..VK_RMENU, VK_CAPITAL] then Exit;
  Push(Id, Ord(eKeyDown), 0, 0, 0, ShortCutToText(ShortCut(Key, Shift)));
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

{ ---- a form that is drawn on another ---- }

procedure TPlot.Paint;
begin
  if Item.Picture <> nil then Canvas.Draw(0, 0, Item.Picture);
end;

procedure TGrip.Paint;
begin
  if (Self = TSheet(Item.C).Keys) or (Self = TSheet(Item.C).Glass) then Exit;
  if Corner then
  begin
    Canvas.Brush.Color := clGrayText;
    Canvas.FillRect(ClientRect);
    Exit;
  end;
  Canvas.Brush.Color := clHighlight;
  Canvas.FillRect(ClientRect);
  if At = 0 then Exit;
  Canvas.Brush.Color := clWindow;
  Canvas.FillRect(1, 1, Width - 1, Height - 1);
end;

procedure TGrip.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  TSheet(Item.C).Press(ClientToScreen(Point(X, Y)), Ord(Button), At, Shift);
end;

procedure TGrip.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  TSheet(Item.C).Tell(eMouseMove, ClientToScreen(Point(X, Y)), 0, At);
end;

procedure TGrip.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  TSheet(Item.C).Tell(eMouseUp, ClientToScreen(Point(X, Y)), Ord(Button), At);
end;

{ The arrows, Enter and Escape are for what is chosen, and not for the
  window: they would go to another field, or to its buttons. }
procedure TGrip.KeyDown(var Key: Word; Shift: TShiftState);
begin
  Item.KeyDown(Self, Key, Shift);
  if Key in [VK_LEFT, VK_RIGHT, VK_UP, VK_DOWN, VK_RETURN, VK_ESCAPE] then Key := 0;
end;

procedure TSheet.Design;
var
  I: Integer;
  function Part(At: Integer): TGrip;
  begin
    Result := TGrip.Create(Item.Win.C);       { it is no part of the form }
    Result.Item := Item;
    Result.At := At;
    Result.Parent := Self;
  end;
begin
  Designer := TDesigner.Create;
  TDesigner(Designer).Sheet := Self;
  BorderStyle := bsNone;
  AutoScroll := False;
  Keys := Part(0);
  Keys.SetBounds(0, 0, 1, 1);
  Keys.TabStop := True;
  Keys.OnEnter := @Item.Enter;
  Keys.OnExit := @Item.Leave;
  {$IFDEF LCLcocoa}
  { A memo there tells the LCL nothing of a click, so a clear control lies
    over all of it.  GTK and Windows would not draw what is behind. }
  Glass := Part(0);
  Glass.SetBounds(0, 0, 32000, 32000);
  {$ENDIF}
  for I := 0 to 11 do
  begin
    Grips[I] := Part(Max(I - 3, 0));
    Grips[I].Visible := False;
  end;
end;

{ what is made while this is on belongs to the form that is designed }
procedure TSheet.Making(Yes: Boolean);
begin
  SetDesigning(Yes, False);
end;

{ GTK tells a control of the button and then the form behind it, which is
  once too much, and its LCL takes that for a double click.  So what is one
  is found out here, for all three. }
{ the keys held, as Gui.Key says them in a mouse event }
function HeldKeys(Shift: TShiftState): string;
begin
  Result := '';
  if ssShift in Shift then Result := Result + '+Shift';
  if ssCtrl in Shift then Result := Result + '+Ctrl';
  if ssAlt in Shift then Result := Result + '+Alt';
  if ssMeta in Shift then Result := Result + '+Meta';
  Delete(Result, 1, 1);
end;

procedure TSheet.Press(const Screen: TPoint; Button, Grip: LongInt; Shift: TShiftState);
begin
  if Held then Exit;
  Held := True;
  Pressed := Grip;
  if Keys.CanFocus then Keys.SetFocus;
  Twice := (Button = Ord(mbLeft)) and (GetTickCount64 - When <= GetDoubleClickTime)
           and (Abs(Screen.X - Last.X) < 8) and (Abs(Screen.Y - Last.Y) < 8);
  Last := Screen;
  When := GetTickCount64;
  Tell(eMouseDown, Screen, Button, Grip, HeldKeys(Shift));
end;

procedure TSheet.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  Press(ClientToScreen(Point(X, Y)), Ord(Button), 0, Shift);
end;

procedure TSheet.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  Tell(eMouseMove, ClientToScreen(Point(X, Y)), 0, 0);
end;

procedure TSheet.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  Tell(eMouseUp, ClientToScreen(Point(X, Y)), Ord(Button), 0);
end;

{ A click that is the second is told after the button is up, as a page does. }
procedure TSheet.Tell(E: TNews; const Screen: TPoint; Button, Grip: LongInt; const Mods: string);
var
  P: TPoint;
begin
  if E = eMouseUp then
  begin
    if not Held then Exit;
    Held := False;
  end;
  P := ScreenToClient(Screen);
  Push(Item.Id, Ord(E), P.X, P.Y, Button, Mods, Grip);
  if (E = eMouseUp) and Twice then
  begin
    Push(Item.Id, Ord(eDblClick), P.X, P.Y, Button, '', Grip);
    Twice := False;
    When := 0;                                { a third click begins anew }
  end;
end;

{ The frame round a place, with no handles (How is 0), with those a
  window has (1), or with all eight (2).  They stay inside the form. }
procedure TSheet.Frame(X, Y, W, H, How: Integer);
const
  Size = 7;
  Shapes: array[1..8] of TCursor = (crSizeNWSE, crSizeNS, crSizeNESW, crSizeWE, crSizeWE, crSizeNESW, crSizeNS, crSizeNWSE);
var
  I, K, DX, DY: Integer;
  L, T, R, B: Integer;
begin
  if Glass <> nil then Glass.BringToFront;
  L := Max(X - 1, 0);
  T := Max(Y - 1, 0);
  R := Min(X + W, Width - 1);
  B := Min(Y + H, Height - 1);
  Grips[0].SetBounds(L, T, R - L + 1, 1);
  Grips[1].SetBounds(L, B, R - L + 1, 1);
  Grips[2].SetBounds(L, T, 1, B - T + 1);
  Grips[3].SetBounds(R, T, 1, B - T + 1);
  for I := 0 to 3 do
  begin
    Grips[I].Visible := (W > 0) and (H > 0);
    Grips[I].BringToFront;
  end;
  for I := 1 to 8 do
  begin
    { one that is held stays where it is: Cocoa asks it where the mouse is }
    if Held and (I = Pressed) then Continue;
    K := I - 1;
    if K > 3 then Inc(K);                     { the middle is none }
    DX := K mod 3;
    DY := K div 3;
    with Grips[I + 3] do
    begin
      SetBounds(EnsureRange(X + W * DX div 2 - Size div 2, 0, Max(Self.Width - Size, 0)),
                EnsureRange(Y + H * DY div 2 - Size div 2, 0, Max(Self.Height - Size, 0)), Size, Size);
      Cursor := Shapes[I];
      Visible := (W > 0) and (H > 0) and ((How = 2) or (How = 1) and (DX > 0) and (DY > 0) and (DX + DY > 2));
      BringToFront;
    end;
  end;
end;

{ S has a place on each line, as X Y W H.  The marks of before go. }
procedure TSheet.Marks(const S: string);
const
  Size = 5;
var
  L, Words: TStringList;
  I, C, X, Y, W, H: Integer;
  G: TGrip;
begin
  if Corners = nil then Corners := TList.Create;
  for I := 0 to Corners.Count - 1 do TGrip(Corners[I]).Free;
  Corners.Clear;
  L := TStringList.Create;
  Words := TStringList.Create;
  try
    L.Text := S;
    Words.Delimiter := ' ';
    for I := 0 to L.Count - 1 do
    begin
      Words.DelimitedText := L[I];
      if Words.Count <> 4 then Continue;
      X := StrToInt(Words[0]); Y := StrToInt(Words[1]); W := StrToInt(Words[2]); H := StrToInt(Words[3]);
      for C := 0 to 3 do
      begin
        G := TGrip.Create(Item.Win.C);
        G.Item := Item;
        G.At := 0;
        G.Corner := True;
        G.Parent := Self;
        G.SetBounds(EnsureRange(X + (C mod 2) * W - Size div 2, 0, Max(Width - Size, 0)),
                    EnsureRange(Y + (C div 2) * H - Size div 2, 0, Max(Height - Size, 0)), Size, Size);
        G.BringToFront;
        Corners.Add(G);
      end;
    end;
  finally
    Words.Free;
    L.Free;
  end;
end;

{ Each message to what stands on the sheet comes here first; True is that
  it goes no further.  A label has no window, so its parent is told: the
  place says what was meant, and not Sender. }
function TDesigner.IsDesignMsg(Sender: TControl; var Message: TLMessage): Boolean;
var
  P: TPoint;
  Button: Integer;
begin
  Result := True;
  Button := -1;
  case Message.Msg of
    LM_KEYFIRST..LM_KEYLAST, LM_CONTEXTMENU: Exit;
    LM_MOUSEWHEEL:
      begin
        Message.Result := 1;                  { heard, or a spin edit turns }
        Exit;
      end;
    LM_NCHITTEST:                             { Windows: the mouse is for what is behind, the sheet }
      begin
        Message.Result := -1;
        Exit;
      end;
    LM_LBUTTONDOWN, LM_LBUTTONDBLCLK, LM_LBUTTONTRIPLECLK, LM_LBUTTONQUADCLK, LM_LBUTTONUP: Button := Ord(mbLeft);
    LM_RBUTTONDOWN, LM_RBUTTONDBLCLK, LM_RBUTTONTRIPLECLK, LM_RBUTTONQUADCLK, LM_RBUTTONUP: Button := Ord(mbRight);
    LM_MBUTTONDOWN, LM_MBUTTONDBLCLK, LM_MBUTTONTRIPLECLK, LM_MBUTTONQUADCLK, LM_MBUTTONUP: Button := Ord(mbMiddle);
    LM_MOUSEMOVE: ;
  else
    Exit(False);
  end;
  P := Sender.ClientToScreen(SmallPointToPoint(TLMMouse(Message).Pos));
  case Message.Msg of
    LM_MOUSEMOVE: Sheet.Tell(eMouseMove, P, 0, 0);
    LM_LBUTTONUP, LM_RBUTTONUP, LM_MBUTTONUP: Sheet.Tell(eMouseUp, P, Button, 0);
  else
    Sheet.Press(P, Button, 0, KeysToShiftState(TLMMouse(Message).Keys));
  end;
end;

procedure TDesigner.UTF8KeyPress(var UTF8Key: TUTF8Char);
begin
  UTF8Key := '';
end;

procedure TDesigner.PaintGrid;
const
  Step = 8;
var
  R: TRect;
  X, Y: Integer;
begin
  R := Sheet.Canvas.ClipRect;
  IntersectRect(R, R, Sheet.ClientRect);
  for Y := R.Top div Step to R.Bottom div Step do
    for X := R.Left div Step to R.Right div Step do Sheet.Canvas.Pixels[X * Step, Y * Step] := clBtnShadow;
end;

{ what Lazarus' own designer does more }
procedure TDesigner.Modified; begin end;
procedure TDesigner.Notification(AComponent: TComponent; Operation: TOperation); begin end;
procedure TDesigner.ValidateRename(AComponent: TComponent; const CurName, NewName: string); begin end;
function TDesigner.GetShiftState: TShiftState; begin Result := []; end;
procedure TDesigner.SelectOnlyThisComponent(AComponent: TComponent); begin end;
function TDesigner.UniqueName(const BaseName: string): string; begin Result := BaseName; end;
procedure TDesigner.PrepareFreeDesigner(AFreeComponent: Boolean); begin end;

{ where the inside of what holds others begins, on its sheet }
function InsideOf(T: TItem): TPoint;
begin
  Result := Point(0, 0);
  if (T.Sheet = nil) or not (T.C is TWinControl) then Exit;
  Result := TSheet(T.Sheet.C).ScreenToClient(TWinControl(T.C).ClientToScreen(Point(0, 0)));
end;

{ the page whose tab is at a place of the sheet, or 0 }
function PageAt(T: TItem; X, Y: Integer): LongInt;
var
  K, I: Integer;
begin
  Result := 0;
  if (T.Kind <> kPageControl) or (T.Sheet = nil) then Exit;
  K := TPageControl(T.C).IndexOfTabAt(TPageControl(T.C).ScreenToClient(TSheet(T.Sheet.C).ClientToScreen(Point(X, Y))));
  if (K < 0) or (K >= TPageControl(T.C).PageCount) then Exit;
  for I := 1 to Items.Count - 1 do
    if (Items[I] <> nil) and (TItem(Items[I]).C = TPageControl(T.C).Pages[K]) then Result := I;
end;

{ ---- a program that runs beside ---- }

constructor TRunner.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  P := TProcess.Create(nil);
  P.Options := [poUsePipes, poStderrToOutPut, poNoConsole];
  {$IFDEF UNIX}
  P.OnForkEvent := @Fork;
  {$ENDIF}
  Clock := TTimer.Create(nil);
  Clock.Enabled := False;
  Clock.Interval := 30;
  Clock.OnTimer := @Tick;
end;

destructor TRunner.Destroy;
begin
  Clock.Free;
  try
    if Runs then Kill(True);
  except
    on E: Exception do Failed('stop', E);
  end;
  P.Free;
  inherited Destroy;
end;

function TRunner.Runs: Boolean;
begin
  Result := Clock.Enabled;
end;

{ in the new process, before it becomes the other program: a group of its
  own, so that Stop reaches what it starts itself }
procedure TRunner.Fork(Sender: TObject);
begin
  {$IFDEF UNIX}
  FpSetSid;
  FpSignal(SIGPIPE, signalhandler(SIG_DFL));
  {$ENDIF}
end;

procedure TRunner.Start;
var
  All: TStringList;
  I: Integer;
begin
  if Runs then raise Exception.Create('it runs already');
  {$IFDEF UNIX}
  { writing to a program that has ended is an error, and not our end }
  FpSignal(SIGPIPE, signalhandler(SIG_IGN));
  {$ENDIF}
  Got := '';
  Code := NoValue;
  Ending := 0;
  All := TStringList.Create;
  try
    { what is set is added to what there is; no variable at all means that
      it has ours }
    All.Assign(P.Environment);
    if All.Count > 0 then
    begin
      for I := 1 to GetEnvironmentVariableCount do
        if (GetEnvironmentString(I) <> '') and (GetEnvironmentString(I)[1] <> '=') and
           (All.IndexOfName(Copy(GetEnvironmentString(I), 1, Pos('=', GetEnvironmentString(I)) - 1)) < 0)
        then P.Environment.Add(GetEnvironmentString(I));
    end;
    try
      P.Execute;
    finally
      P.Environment.Assign(All);
    end;
  finally
    All.Free;
  end;
  Clock.Enabled := True;
end;

procedure TRunner.Kill(Hard: Boolean);
{$IFNDEF UNIX}
var
  K: TProcess;
{$ENDIF}
begin
  {$IFDEF UNIX}
  if Hard then FpKill(-P.ProcessID, SIGKILL) else FpKill(-P.ProcessID, SIGTERM);
  {$ELSE}
  { with what it has started; and it alone, should there be no taskkill }
  K := TProcess.Create(nil);
  try
    K.Options := [poNoConsole, poWaitOnExit];
    K.Executable := 'taskkill';
    K.Parameters.Add('/T');
    K.Parameters.Add('/F');
    K.Parameters.Add('/PID');
    K.Parameters.Add(IntToStr(P.ProcessID));
    try
      K.Execute;
    except
    end;
  finally
    K.Free;
  end;
  if P.Running then P.Terminate(1);
  {$ENDIF}
end;

{ It is asked to end, and has two seconds for that. }
procedure TRunner.Stop;
begin
  if not Runs then Exit;
  Kill(False);
  if Ending = 0 then Ending := GetTickCount64;
end;

procedure TRunner.Read;
var
  N, L: LongInt;
begin
  while Length(Got) < Enough do
  begin
    N := P.Output.NumBytesAvailable;
    if N <= 0 then Exit;
    if N > 65536 then N := 65536;
    L := Length(Got);
    SetLength(Got, L + N);
    N := P.Output.Read(Got[L + 1], N);
    SetLength(Got, L + Max(N, 0));
    if N <= 0 then Exit;
  end;
end;

{ Take moves what may be fetched from Got to Given.  A character of which
  only the beginning has come waits for the rest, and what is no UTF-8 is
  a question mark, one for each byte. }
procedure TRunner.Take;
var
  Bad, From: PtrInt;
begin
  Given := Got;
  Got := '';
  From := 0;
  repeat
    Bad := FindInvalidUTF8Codepoint(PChar(Given) + From, Length(Given) - From);
    if Bad < 0 then Break;
    Bad := Bad + From;
    if Runs and (Length(Given) - Bad < 4) and (UTF8CodepointSizeFast(PChar(Given) + Bad) > Length(Given) - Bad) then
    begin
      Got := Copy(Given, Bad + 1, 4);
      SetLength(Given, Bad);
      Break;
    end;
    Given[Bad + 1] := '?';
    From := Bad + 1;
  until False;
  Given := StringReplace(Given, #13#10, #10, [rfReplaceAll]);
end;

procedure TRunner.Tick(Sender: TObject);
var
  Alive: Boolean;
  Had: Integer;
begin
  try
    Alive := P.Running;           { asked before its last words are read }
    Had := Length(Got);
    Read;
    if Length(Got) > Had then PushOnce(Item.Id, Ord(eOutput));
    if Alive then
    begin
      if (Ending <> 0) and (GetTickCount64 > Ending + 2000) then Kill(True);
      Exit;
    end;
    if P.Output.NumBytesAvailable > 0 then Exit;
    Clock.Enabled := False;
    {$IFDEF UNIX}
    if wifexited(P.ExitStatus) then Code := wexitstatus(P.ExitStatus) else Code := -(P.ExitStatus and 127);
    {$ELSE}
    Code := P.ExitStatus;
    {$ENDIF}
    P.CloseInput;
    P.CloseOutput;
    Push(Item.Id, Ord(eEnded));
  except
    on E: Exception do
    begin
      Clock.Enabled := False;
      Failed('reading from a program', E);
      Push(Item.Id, Ord(eEnded));
    end;
  end;
end;

{ ---- the code editor ---- }

{$IFDEF CODEEDIT}
constructor TInk.Create(AOwner: TComponent);
var
  I: Integer;
  M: Boolean;
begin
  inherited Create(AOwner);
  for I := 0 to High(InkNames) do
    for M := False to True do
    begin
      Look[I, M] := TSynHighlighterAttributes.Create(InkNames[I], InkNames[I] + BoolToStr(M, '!', ''));
      AddAttribute(Look[I, M]);
      if M or (I = 5) then
      begin
        Look[I, M].FrameColor := $3030d0;
        Look[I, M].FrameEdges := sfeBottom;
        Look[I, M].FrameStyle := slsWaved;
      end;
    end;
end;

{ The colours of a scheme.  '' is the page's (see .m9-codeedit in
  web/gui.css), light or dark as the desktop is.  'Classic' is Delphi's
  Classic: yellow on dark blue, keywords white and bold, comments silver
  and in italics, strings aqua. }
procedure TInk.Colour(E: TSynEdit);
const
  { the inks of code, then those of Markdown (Gui.Ink): a heading, strong,
    emphasis, code, a quotation's bar, a link }
  Inks: array[Boolean, 1..11] of TColor = (($a03010, $6a5a00, $206020, $808080, $2020c0, $a03010, clNone, clNone, $206020, $808080, $c06000),
                                          ($ffa870, $90c8e0, $90d090, $909090, $8080ff, $ffa870, clNone, clNone, $90d090, $909090, $ffc080));
  Classic: array[0..11] of TColor = ($00ffff, $ffffff, $00ffff, $ffff00, $c0c0c0, $8080ff, $ffffff, $00ffff, $00ffff, $ffff00, $c0c0c0, $ffffff);
  { code in Markdown on a ground of its own }
  Grounds: array[Boolean] of TColor = ($f2f0ee, $383430);
var
  I: Integer;
  M, D: Boolean;
begin
  D := Dark;
  for I := 0 to High(InkNames) do
    for M := False to True do
    begin
      if Scheme = 'Classic' then Look[I, M].Foreground := Classic[I]
      else if I = 0 then Look[I, M].Foreground := clNone
      else Look[I, M].Foreground := Inks[D, I];
      if M or (I = 5) then
        if Scheme = 'Classic' then Look[I, M].FrameColor := $6060ff else Look[I, M].FrameColor := $3030d0;
    end;
  for M := False to True do
  begin
    Look[1, M].Style := [fsBold];
    Look[4, M].Style := [fsItalic];
    Look[6, M].Style := [fsBold];
    Look[7, M].Style := [fsBold];
    Look[8, M].Style := [fsItalic];
    if Scheme = 'Classic' then Look[9, M].Background := clNone else Look[9, M].Background := Grounds[D];
    Look[11, M].Style := [fsUnderline];
  end;
  if E = nil then Exit;
  if Scheme = 'Classic' then
  begin
    E.Color := $800000;
    E.Font.Color := $00ffff;
    E.SelectedColor.Background := $c0c0c0;
    E.SelectedColor.Foreground := $800000;
    E.Gutter.Color := clBtnFace;
    E.Gutter.LineNumberPart.MarkupInfo.Background := clBtnFace;
    E.Gutter.LineNumberPart.MarkupInfo.Foreground := clBlack;
    E.BracketMatchColor.Background := clNone;
    E.BracketMatchColor.Foreground := clWhite;
  end
  else
  begin
    E.Color := clWindow;
    E.Font.Color := clWindowText;
    E.SelectedColor.Background := clHighlight;
    E.SelectedColor.Foreground := clHighlightText;
    E.Gutter.Color := clBtnFace;
    E.Gutter.LineNumberPart.MarkupInfo.Background := clBtnFace;
    E.Gutter.LineNumberPart.MarkupInfo.Foreground := clBtnText;
    E.BracketMatchColor.Background := clNone;
    E.BracketMatchColor.Foreground := clNone;
  end;
  E.BracketMatchColor.Style := [fsBold];
  E.Invalidate;
end;

{ the numbers at the beginning of a line of ours }
function NextNumber(const S: string; var P: Integer): Integer;
begin
  Result := 0;
  while (P <= Length(S)) and (S[P] in ['0'..'9']) do
  begin
    Result := 10 * Result + Ord(S[P]) - Ord('0');
    Inc(P);
  end;
  Inc(P);
end;

{ lines of: row, column, length, ink; in the order of the text }
procedure TInk.PutColors(const S: string);
var
  P, R, N: Integer;
begin
  SetLength(Rows, 0);
  P := 1;
  while P <= Length(S) do
  begin
    R := NextNumber(S, P);
    if R > Length(Rows) then SetLength(Rows, R + 256);
    N := Length(Rows[R - 1]);
    SetLength(Rows[R - 1], N + 1);
    Rows[R - 1][N].From := NextNumber(S, P);
    Rows[R - 1][N].Len := NextNumber(S, P);
    Rows[R - 1][N].Ink := Min(NextNumber(S, P), High(InkNames));
  end;
end;

{ lines of: row, column, and why }
procedure TInk.PutMarks(const S: string);
var
  P, Q: Integer;
  M: TMark;
begin
  SetLength(Marks, 0);
  P := 1;
  while P <= Length(S) do
  begin
    M.Row := NextNumber(S, P);
    M.Col := NextNumber(S, P);
    Q := P;
    while (Q <= Length(S)) and (S[Q] <> #10) do Inc(Q);
    M.Why := Copy(S, P, Q - P);
    P := Q + 1;
    SetLength(Marks, Length(Marks) + 1);
    Marks[High(Marks)] := M;
  end;
end;

{ lines of: row, and 0 a breakpoint or 1 stopped }
procedure TInk.PutShades(const S: string);
var
  P: Integer;
  L: TPoint;
begin
  SetLength(Shades, 0);
  P := 1;
  while P <= Length(S) do
  begin
    L.X := NextNumber(S, P);
    L.Y := NextNumber(S, P);           { it steps over the line's end too }
    SetLength(Shades, Length(Shades) + 1);
    Shades[High(Shades)] := L;
  end;
end;

{ a row's shade: 1 stopped over 0 a breakpoint, or -1 }
function TInk.ShadeOf(Row: Integer): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(Shades) do
    if (Shades[I].X = Row) and (Shades[I].Y > Result) then Result := Shades[I].Y;
end;

{ the first mark in a row, or -1 }
function TInk.MarkOf(Row: Integer): Integer;
begin
  for Result := 0 to High(Marks) do
    if Marks[Result].Row = Row then Exit;
  Result := -1;
end;

{ the byte, from 0, at which a column of Text begins }
function TInk.ByteAt(Col: Integer): Integer;
begin
  Result := UTF8CodepointToByteIndex(PChar(Text), Length(Text), Max(Col - 1, 0));
  if Result < 0 then Result := Length(Text);
end;

procedure TInk.SetLine(const NewValue: string; LineNumber: Integer);
var
  M: Integer;
begin
  inherited;
  Text := NewValue;
  Past := 0;
  K := 0;
  AtEnd := False;
  MarkA := -1;
  MarkB := -1;
  M := MarkOf(LineNumber + 1);
  if M >= 0 then
  begin
    MarkA := ByteAt(Marks[M].Col);
    MarkB := MarkA;
    while (MarkB < Length(Text)) and (Text[MarkB + 1] in ['0'..'9', 'A'..'Z', 'a'..'z', '_', #128..#255]) do Inc(MarkB);
    if MarkB = MarkA then Inc(MarkB);
  end;
  Next;
end;

procedure TInk.Next;
var
  R, A, B: Integer;
begin
  Here := Past;
  if Here >= Length(Text) then
  begin
    AtEnd := True;
    Exit;
  end;
  Past := Length(Text);
  Ink := 0;
  R := LineIndex;
  if (R >= 0) and (R < Length(Rows)) then
    while K < Length(Rows[R]) do
    begin
      A := ByteAt(Rows[R][K].From);
      B := ByteAt(Rows[R][K].From + Rows[R][K].Len);
      if B <= Here then
      begin
        Inc(K);
        Continue;
      end;
      if A > Here then Past := A
      else
      begin
        Past := B;
        Ink := Rows[R][K].Ink;
      end;
      Break;
    end;
  Marked := (MarkA <= Here) and (Here < MarkB);
  if Marked then Past := Min(Past, MarkB)
  else if MarkA > Here then Past := Min(Past, MarkA);
end;

function TInk.GetEol: Boolean;
begin
  Result := AtEnd;
end;

function TInk.GetToken: string;
begin
  Result := Copy(Text, Here + 1, Past - Here);
end;

procedure TInk.GetTokenEx(out TokenStart: PChar; out TokenLength: Integer);
begin
  TokenStart := PChar(Text) + Here;
  TokenLength := Past - Here;
end;

function TInk.GetTokenAttribute: TSynHighlighterAttributes;
begin
  Result := Look[Ink, Marked];
end;

function TInk.GetTokenKind: Integer;
begin
  Result := Ink;
end;

function TInk.GetTokenPos: Integer;
begin
  Result := Here;
end;

function TInk.GetDefaultAttribute(Index: Integer): TSynHighlighterAttributes;
begin
  Result := nil;
end;

var
  Tip: TTip = nil;
  TipOf: TItem = nil;           { the code editor it stands beside }
  TipAtMouse: Boolean;          { for a word under the mouse; else at the cursor }
  TipLine: Integer;             { the cursor's line when it was shown there }
  Hovered: TItem = nil;         { a Hover told and not answered yet }
  HoverAt: TPoint;              { where its tip goes, on the screen }
  HoverRect: TRect;             { the word, in the editor }
  Resting: TTimer = nil;        { the mouse still over a code editor: a Hover when it fires }
  RestOn: TItem = nil;          { the editor it is still over }
  RestAt: TPoint;               { where, in that editor }
  Tracing: Boolean = False;     { M9GUI_TRACE=1: hovering said on standard error }

procedure TTip.Paint;
var
  I, X, Y, H: Integer;
  L: TStringList;
  procedure Part(const S: string);
  begin
    Canvas.TextOut(X, Y, S);
    Inc(X, Canvas.TextWidth(S));
  end;
  procedure Line(const S: string);
  var
    P, From: Integer;
  begin
    X := 4;
    From := 1;
    for P := 1 to Length(S) do
      if S[P] in [#1, #2] then
      begin
        Part(Copy(S, From, P - From));
        if S[P] = #1 then Canvas.Font.Style := [fsBold] else Canvas.Font.Style := [];
        From := P + 1;
      end;
    Part(Copy(S, From, Length(S) - From + 1));
    Canvas.Font.Style := [];
  end;
begin
  { Delphi's colours, the same on every desktop: a theme's tooltip colours
    can be dark on dark }
  Canvas.Brush.Color := $e1ffff;
  Canvas.FillRect(ClientRect);
  Canvas.Pen.Color := $808080;
  Canvas.Frame(ClientRect);
  Canvas.Font.Color := clBlack;
  Canvas.Brush.Style := bsClear;
  H := Canvas.TextHeight('Ay');
  L := TStringList.Create;
  try
    L.Text := Said;
    Y := 3;
    for I := 0 to L.Count - 1 do
    begin
      Line(L[I]);
      Inc(Y, H);
    end;
  finally
    L.Free;
  end;
end;

procedure TTip.Say(const S: string; const At: TPoint; AFont: TFont);
var
  L: TStringList;
  I, W, H: Integer;
  T: string;
  R: TRect;
  M: TMonitor;
begin
  Said := S;
  Canvas.Font.Assign(AFont);
  Canvas.Font.Color := clBlack;
  Font.Assign(AFont);
  Color := $e1ffff;
  L := TStringList.Create;
  try
    L.Text := S;
    W := 0;
    for I := 0 to L.Count - 1 do
    begin
      { bold is wider: measured so, as a whole }
      Canvas.Font.Style := [];
      T := StringReplace(StringReplace(L[I], #1, '', [rfReplaceAll]), #2, '', [rfReplaceAll]);
      if Pos(#1, L[I]) > 0 then Canvas.Font.Style := [fsBold];
      W := Max(W, Canvas.TextWidth(T));
    end;
    Canvas.Font.Style := [];
    H := Max(L.Count, 1) * Canvas.TextHeight('Ay') + 6;
  finally
    L.Free;
  end;
  R := Rect(At.X, At.Y, At.X + W + 10, At.Y + H);
  { on the screen it is shown on, all of it }
  M := Screen.MonitorFromPoint(At);
  if M <> nil then
  begin
    if R.Right > M.WorkareaRect.Right then R := Rect(M.WorkareaRect.Right - (R.Right - R.Left), R.Top, M.WorkareaRect.Right, R.Bottom);
    if R.Left < M.WorkareaRect.Left then R := Rect(M.WorkareaRect.Left, R.Top, M.WorkareaRect.Left + (R.Right - R.Left), R.Bottom);
  end;
  ActivateHint(R, StringReplace(StringReplace(S, #1, '', [rfReplaceAll]), #2, '', [rfReplaceAll]));
  Invalidate;
end;

procedure HideTip;
begin
  if (Tip <> nil) and Tip.Visible then Tip.Hide;
  TipOf := nil;
end;

function InkOf(T: TItem): TInk;
begin
  Result := TInk(TSynEdit(T.C).Highlighter);
end;

procedure TItem.Status(Sender: TObject; Changes: TSynStatusChanges);
begin
  if (TipOf = Self) and (scCaretY in Changes) and (TipAtMouse or (TSynEdit(C).CaretY <> TipLine)) then HideTip;
  if (Changes * [scCaretX, scCaretY, scSelection] <> []) and not Setting then PushOnce(Id, Ord(eSelection));
end;

{ a line with a mark has another ground }
procedure TItem.LineLook(Sender: TObject; Line: Integer; var Special: Boolean; Look: TSynSelectedColor);
var
  S: Integer;
begin
  { a debugger's line first: where the program stopped, a breakpoint }
  S := InkOf(Self).ShadeOf(Line);
  if S >= 0 then
  begin
    Special := True;
    if S = 1 then
      if Dark or (InkOf(Self).Scheme = 'Classic') then Look.Background := $1f5a5a else Look.Background := $a8f4ff
    else
      if Dark or (InkOf(Self).Scheme = 'Classic') then Look.Background := $2a2a78 else Look.Background := $c8c8ff;
    Look.Foreground := clNone;
    Exit;
  end;
  if InkOf(Self).MarkOf(Line) < 0 then Exit;
  Special := True;
  if InkOf(Self).Scheme = 'Classic' then Look.Background := $500060
  else if Dark then Look.Background := $30305a else Look.Background := $e4e4ff;
  Look.Foreground := clNone;     { the words keep their own; it was white }
end;

{ a column that counts characters, for one that counts bytes, and back }
function ToByte(E: TSynEdit; Row, Col: Integer): Integer;
var
  S: string;
begin
  if (Row < 1) or (Row > E.Lines.Count) then Exit(1);
  S := E.Lines[Row - 1];
  Result := UTF8CodepointToByteIndex(PChar(S), Length(S), Max(Col - 1, 0)) + 1;
  if (Result < 1) or (Result > Length(S) + 1) then Result := Length(S) + 1;
end;

function ToColumn(E: TSynEdit; const P: TPoint): Integer;
begin
  if (P.Y < 1) or (P.Y > E.Lines.Count) then Exit(P.X);
  Result := UTF8Length(Copy(E.Lines[P.Y - 1], 1, P.X - 1)) + 1;
end;

procedure PutSelection(E: TSynEdit; Row, Col, ToRow, ToCol: Integer);
var
  A, B: TPoint;
begin
  Row := EnsureRange(Row, 1, Max(E.Lines.Count, 1));
  ToRow := EnsureRange(ToRow, 1, Max(E.Lines.Count, 1));
  A := Point(ToByte(E, Row, Col), Row);
  B := Point(ToByte(E, ToRow, ToCol), ToRow);
  E.LogicalCaretXY := B;
  E.BlockBegin := A;
  E.BlockEnd := B;
  { one that was out of sight is seen in the middle }
  if (B.Y < E.TopLine) or (B.Y >= E.TopLine + E.LinesInWindow) then E.TopLine := Max(B.Y - E.LinesInWindow div 2, 1);
  E.EnsureCursorPosVisible;
end;

{ a click on the tip is its editor's Click, and the tip goes: the IDE's
  debugger changes the value it shows }
procedure TTip.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  T: TItem;
begin
  T := TipOf;
  HideTip;
  if T <> nil then Push(T.Id, Ord(eClick));
end;

{ S beside code editor T: where the mouse rests after a Hover, else
  under the cursor.  '' takes it away. }
procedure ShowTip(T: TItem; const S: string);
var
  E: TSynEdit;
  P: TPoint;
begin
  E := TSynEdit(T.C);
  if S = '' then
  begin
    if Hovered = T then Hovered := nil;
    if TipOf = T then HideTip;
    Exit;
  end;
  if Tip = nil then Tip := TTip.Create(Application);
  if Hovered = T then
  begin
    P := HoverAt;
    TipAtMouse := True;
    Hovered := nil;
  end
  else
  begin
    P := E.RowColumnToPixels(E.CaretXY);
    P := E.ClientToScreen(Point(P.X, P.Y + E.LineHeight + 2));
    TipAtMouse := False;
    TipLine := E.CaretY;
  end;
  TipOf := T;
  Tip.Say(S, P, E.Font);
end;

{ under the mouse, what a mark says.  A word is told by Rested, from
  the editor's own mouse moves: Cocoa never asks a SynEdit for a hint. }
procedure TItem.Why(Sender: TObject; Info: PHintInfo);
var
  E: TSynEdit;
  Row, M, Top: Integer;
begin
  E := TSynEdit(C);
  Row := E.PixelsToRowColumn(Info^.CursorPos).Y;
  M := InkOf(Self).MarkOf(Row);
  Top := E.RowColumnToPixels(Point(1, Row)).Y;
  { only here: on another line it is asked again }
  Info^.CursorRect := Rect(0, Top, E.Width, Top + E.LineHeight);
  if M >= 0 then Info^.HintStr := InkOf(Self).Marks[M].Why else Info^.HintStr := '';
end;

function InWord(Ch: Char): Boolean;
begin
  Result := Ch in ['0'..'9', 'A'..'Z', 'a'..'z', '_', #128..#255];
end;

{ the mouse has rested at RestAt: the word there is a Hover for the
  program, which may answer with a Tip }
procedure TItem.Rested(Sender: TObject);
var
  E: TSynEdit;
  Row, A, B: Integer;
  L: TPoint;
  S: string;
begin
  Resting.Enabled := False;
  if RestOn <> Self then Exit;
  RestOn := nil;
  E := TSynEdit(C);
  if not E.IsVisible or not PtInRect(E.ClientRect, E.ScreenToClient(Mouse.CursorPos)) then Exit;
  Row := E.PixelsToRowColumn(RestAt).Y;
  if (Row < 1) or (Row > E.Lines.Count) then Exit;
  if InkOf(Self).MarkOf(Row) >= 0 then Exit;     { the mark's hint says it }
  L := E.PixelsToLogicalPos(RestAt);
  S := E.Lines[Row - 1];
  A := L.X;
  if (A < 1) or (A > Length(S)) or not InWord(S[A]) then Exit;
  while (A > 1) and InWord(S[A - 1]) do Dec(A);
  B := L.X;
  while (B < Length(S)) and InWord(S[B + 1]) do Inc(B);
  { the word: when the mouse leaves it, it is asked again }
  HoverRect := Rect(E.LogicalToPhysicalPos(Point(A, Row)).X, Row, E.LogicalToPhysicalPos(Point(B + 1, Row)).X, Row);
  HoverRect.TopLeft := E.RowColumnToPixels(HoverRect.TopLeft);
  HoverRect.BottomRight := E.RowColumnToPixels(HoverRect.BottomRight);
  Inc(HoverRect.Bottom, E.LineHeight);
  HoverAt := E.ClientToScreen(Point(RestAt.X, HoverRect.Bottom + 2));
  Hovered := Self;
  if Tracing then WriteLn(StdErr, 'm9gui: hover row ', Row, ' column ', ToColumn(E, L));
  Push(Id, Ord(eHover), Row, ToColumn(E, L));
end;

{ a tip for a word goes when the mouse leaves it; off the word, the
  clock starts again for the next one }
procedure TItem.CodeMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  Off: Boolean;
begin
  Off := not PtInRect(HoverRect, Point(X, Y));
  if (TipOf = Self) and TipAtMouse and Off then HideTip;
  if (Hovered = Self) and Off then Hovered := nil;
  if Tracing and (RestOn <> Self) then WriteLn(StdErr, 'm9gui: mouse in a code editor at ', X, ' ', Y);
  if Shift * [ssLeft, ssRight, ssMiddle] <> [] then Exit;
  if (Hovered = Self) or ((TipOf = Self) and TipAtMouse and not Off) then Exit;
  if Resting = nil then
  begin
    Resting := TTimer.Create(Application);
    Resting.Interval := 500;
  end;
  Resting.Enabled := False;
  Resting.OnTimer := @Rested;
  RestOn := Self;
  RestAt := Point(X, Y);
  Resting.Enabled := True;
end;

{ Escape takes a tip away, and so does a key under the mouse's }
procedure TItem.CodeKey(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if RestOn = Self then RestOn := nil;           { typing is not resting }
  if TipOf <> Self then Exit;
  if (Key = VK_ESCAPE) or TipAtMouse then HideTip;
end;

procedure TItem.CodeExit(Sender: TObject);
begin
  if TipOf = Self then HideTip;
  if Hovered = Self then Hovered := nil;
  if RestOn = Self then RestOn := nil;
end;

procedure MakeCodeEdit(T: TItem; F: TForm);
var
  E: TSynEdit;
  I: Integer;
begin
  E := TSynEdit.Create(F);
  T.C := E;
  E.Highlighter := TInk.Create(E);
  E.Font.Name := {$IF DEFINED(MSWINDOWS)} 'Consolas' {$ELSEIF DEFINED(DARWIN)} 'Menlo' {$ELSE} 'Monospace' {$ENDIF};
  E.Font.Height := -13;
  E.Font.Quality := fqDefault;
  E.TabWidth := 2;
  E.BlockIndent := 2;
  E.MaxUndo := 100000;
  E.Options := [eoAutoIndent, eoBracketHighlight, eoGroupUndo, eoKeepCaretX, eoTabIndent, eoTabsToSpaces, eoEnhanceHomeKey];
  E.RightEdge := 0;
  { line numbers, and what was changed; no marks, and nothing to fold }
  E.Gutter.MarksPart.Visible := False;
  E.Gutter.CodeFoldPart.Visible := False;
  InkOf(T).Colour(E);
  { these are the menu's in most programs }
  for I := E.Keystrokes.Count - 1 downto 0 do
    if (E.Keystrokes[I].ShortCut = ShortCut(VK_N, [ssCtrl])) or (E.Keystrokes[I].ShortCut = ShortCut(VK_F, [ssCtrl])) then
      E.Keystrokes[I].Free;
  {$IFDEF LCLcocoa}
  { a Mac's Cmd does what Ctrl does: copy, paste, undo, a word left }
  for I := E.Keystrokes.Count - 1 downto 0 do
    if (E.Keystrokes[I].ShortCut and scCtrl <> 0) and (E.Keystrokes.FindShortcut2(MacKey(E.Keystrokes[I].ShortCut), 0) < 0) then
      with E.Keystrokes.Add do
      begin
        Command := E.Keystrokes[I].Command;
        ShortCut := MacKey(E.Keystrokes[I].ShortCut);
      end;
  {$ENDIF}
  E.OnChange := @T.Change;
  E.OnStatusChange := @T.Status;
  E.OnSpecialLineMarkup := @T.LineLook;
  E.OnShowHint := @T.Why;
  E.OnMouseMove := @T.CodeMove;
  E.ShowHint := True;
  E.Hint := ' ';                 { with none it would not be asked }
end;
{$ENDIF}

{ GTK ends the whole process when there is no display.  So the display
  is asked for first, and its absence is an answer the program hears.
  The unit Interfaces makes the widget set, and so opens the display, as
  the library loads: before the program's first statement.  So for GTK
  it is not used, and m9gui_open does what it does.  GTK 3 may have
  Wayland instead of X. }
function HaveDisplay: Boolean;
{$IF DEFINED(LCLgtk2) OR DEFINED(LCLgtk3)}
var
  D: PDisplay;
begin
  {$IFDEF LCLgtk3}
  if GetEnvironmentVariable('WAYLAND_DISPLAY') <> '' then Exit(True);
  {$ENDIF}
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
    { Each line changed in its place, the ones too many taken from the
      end, the new ones put at the end.  A GTK 3 list with the focus
      crashed when its rows were cleared and put in again (a list whose
      ticks change at a click; the debugger's Variables, opened by a
      double click and then stepped). }
    L.BeginUpdate;
    try
      for P := 0 to Min(L.Count, New.Count) - 1 do
        if L[P] <> New[P] then L[P] := New[P];
      while L.Count > New.Count do L.Delete(L.Count - 1);
      for P := L.Count to New.Count - 1 do L.Add(New[P]);
    finally
      L.EndUpdate;
    end;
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

{ a colour as #rrggbb, and back; what is no #rrggbb is the colour it was }
function HexOf(C: TColor): string;
var
  V: TColor;
begin
  V := ColorToRGB(C);
  Result := '#' + LowerCase(IntToHex(Red(V), 2) + IntToHex(Green(V), 2) + IntToHex(Blue(V), 2));
end;

function ColorOfHex(const S: string; Was: TColor): TColor;
var
  V: Integer;
begin
  Result := Was;
  if (Length(S) <> 7) or (S[1] <> '#') or not TryStrToInt('$' + Copy(S, 2, 6), V) then Exit;
  Result := RGBToColor((V shr 16) and 255, (V shr 8) and 255, V and 255);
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
    kMemo:
      begin
        TMemo(T.C).Text := S;
        { a memo that is read only is a log: its last line in sight }
        if TMemo(T.C).ReadOnly then TMemo(T.C).SelStart := Length(TMemo(T.C).Text);
      end;
    kLabel: TLabel(T.C).Caption := S;
    kPanel: TPanel(T.C).Caption := S;
    kCard: TCard(T.C).Caption := S;
    kAlert, kBadge: TControl(T.C).Caption := S;
    kColorButton: TColorButton(T.C).ButtonColor := ColorOfHex(S, TColorButton(T.C).ButtonColor);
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
    kOpenDialog, kSaveDialog, kSelectDirectoryDialog: TOpenDialog(T.C).FileName := S;
    kStatusBar: TStatusLine(T.C).SimpleText := S;
    kToolButton:
      if S = '-' then TToolButton(T.C).Style := tbsDivider
      else
      begin
        TToolButton(T.C).Style := tbsButton;
        TToolButton(T.C).Caption := Marked(S);
      end;
    {$IFDEF CODEEDIT}
    kCodeEdit:
      begin
        PutLines(TSynEdit(T.C).Lines, S);
        TSynEdit(T.C).ClearUndo;
        TSynEdit(T.C).Modified := False;
        TSynEdit(T.C).MarkTextAsSaved;
      end;
    {$ENDIF}
  end;
end;

function HasText(K: TKind): Boolean;
begin
  Result := K in [kWindow, kEdit, kMemo, kLabel, kPanel, kCard, kAlert, kBadge, kColorButton, kButton, kCheckBox, kRadioButton, kRadioGroup, kGroupBox,
                  kTabSheet, kComboBox, kDateEdit, kMenuItem, kAction, kOpenDialog, kSaveDialog,
                  kSelectDirectoryDialog, kCodeEdit, kToolButton, kStatusBar];
end;

function ReadText(T: TItem): string;
begin
  case T.Kind of
    kWindow: Result := T.Title;
    kEdit: Result := TEdit(T.C).Text;
    kMemo: Result := StringReplace(TMemo(T.C).Text, #13#10, #10, [rfReplaceAll]);
    kLabel: Result := TLabel(T.C).Caption;
    kPanel: Result := TPanel(T.C).Caption;
    kCard: Result := TCard(T.C).Caption;
    kAlert, kBadge: Result := TControl(T.C).Caption;
    kColorButton: Result := HexOf(TColorButton(T.C).ButtonColor);
    kButton, kCheckBox, kRadioButton, kRadioGroup, kGroupBox: Result := Unmarked(TOpen(T.C).Caption);
    kTabSheet: Result := TTabSheet(T.C).Caption;
    kComboBox: Result := TComboBox(T.C).Text;
    kDateEdit:
      if TDateEdit(T.C).Date = NullDate then Result := ''
      else Result := FormatDateTime('yyyy"-"mm"-"dd', TDateEdit(T.C).Date);
    kMenuItem: Result := Unmarked(TMenuItem(T.C).Caption);
    kAction: Result := Unmarked(TAction(T.C).Caption);
    kStatusBar: Result := TStatusLine(T.C).SimpleText;
    kToolButton: if TToolButton(T.C).Style = tbsDivider then Result := '-' else Result := Unmarked(TToolButton(T.C).Caption);
    {$IFDEF CODEEDIT}
    kCodeEdit: Result := LinesOf(TSynEdit(T.C).Lines);
    {$ENDIF}
    kOpenDialog, kSaveDialog, kSelectDirectoryDialog:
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
    OnMouseWheel := @T.Wheel;
  end;
end;

procedure Focuses(T: TItem);
begin
  TOpenWin(T.C).OnEnter := @T.Enter;
  TOpenWin(T.C).OnExit := @T.Leave;
  TOpenWin(T.C).OnKeyDown := @T.KeyDown;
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
  F.KeyPreview := True;
  F.OnKeyDown := @T.KeyDown;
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
    FreeAndNil(WidgetSet);        { m9first's }
    CreateWidgetset(TGtk2WidgetSet);
    {$ENDIF}
    Theme(True);                  { before the widget set: GTK reads it as it starts }
    {$IFDEF LCLgtk3}
    FreeAndNil(WidgetSet);        { m9first's }
    CreateWidgetset(TGtk3WidgetSet);
    {$ENDIF}
    Application.Initialize;
    Theme(False);                 { Cocoa's: NSApp is there now }
    NumbersInC;                   { GTK set the locale from the desktop's as it started }
    { a date reads as Gui writes it, whatever the country }
    DefaultFormatSettings.DateSeparator := '-';
    Application.CreateForm(TForm, Form);
    Application.ShowHint := True;
    {$IFDEF CODEEDIT} Tracing := GetEnvironmentVariable('M9GUI_TRACE') = '1'; {$ENDIF}
    Watch := TWatch.Create;
    Watch.WasDark := Dark;
    with TTimer.Create(Form) do
    begin
      Interval := 1000;
      OnTimer := @Watch.Tick;
      Enabled := True;
    end;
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
  if T.Sheet <> nil then F := TForm(T.Sheet.C);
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
        if (T.Win <> nil) and T.Win.Boot then
        begin
          T.BootField := True; T.GtkStyled := True;
          TEdit(T.C).Tag := PtrInt(T);
          {$IFNDEF LCLgtk3} TEdit(T.C).BorderStyle := bsNone; {$ENDIF}
        end;
      end;
    kButton:
      if (T.Win <> nil) and T.Win.Boot then
      begin
        T.C := TBootButton.Create(F);
        TBootButton(T.C).Item := T;
        TBootButton(T.C).OnClick := @T.Click;
        Focuses(T);
      end
      else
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
        if (T.Win <> nil) and T.Win.Boot then TPanel(T.C).OnPaint := @T.PanelRings;
      end;
    kCard:
      begin
        T.C := TCard.Create(F);
        Mouses(T);
      end;
    kAlert:
      begin
        T.C := TBootAlert.Create(F);
        TBootAlert(T.C).Item := T;
      end;
    kBadge:
      begin
        T.C := TBootBadge.Create(F);
        TBootBadge(T.C).Item := T;
        Mouses(T);
      end;
    kMemo:
      begin
        T.C := TMemo.Create(F);
        TMemo(T.C).ScrollBars := ssAutoVertical;
        TMemo(T.C).OnChange := @T.Change;
        TMemo(T.C).OnEditingDone := @T.EditingDone;
        Focuses(T);
        if (T.Win <> nil) and T.Win.Boot then
        begin
          T.BootField := True; T.GtkStyled := True;
          TMemo(T.C).Tag := PtrInt(T);
          {$IFNDEF LCLgtk3} TMemo(T.C).BorderStyle := bsNone; {$ENDIF}
        end;
      end;
    kCheckBox:
      begin
        if (T.Win <> nil) and T.Win.Boot and not OnPageGtk3(P) then
        begin
          T.C := TBootCheck.Create(F);
          TBootCheck(T.C).Item := T;
          TBootCheck(T.C).OnChange := @T.Toggle;
        end
        else
        begin
          T.C := TCheckBox.Create(F);
          TCheckBox(T.C).AutoSize := False;
          TCheckBox(T.C).OnChange := @T.Toggle;
        end;
        Focuses(T);
      end;
    kRadioButton:
      begin
        if (T.Win <> nil) and T.Win.Boot then
        begin
          T.C := TBootCheck.Create(F);
          TBootCheck(T.C).Item := T;
          TBootCheck(T.C).Radio := True;
          TBootCheck(T.C).OnChange := @T.Toggle;
        end
        else
        begin
          T.C := TRadioButton.Create(F);
          TRadioButton(T.C).AutoSize := False;
          TRadioButton(T.C).OnChange := @T.Toggle;
        end;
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
    kProgressBar:
      if (T.Win <> nil) and T.Win.Boot then T.C := TBootProgress.Create(F)
      else T.C := TProgressBar.Create(F);
    kColorButton:
      begin
        T.C := TM9ColorButton.Create(F);
        TColorButton(T.C).ButtonColor := clBlack;
        TColorButton(T.C).OnColorChanged := @T.Change;   { a speed button: no focus, so no Focuses }
      end;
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
        TPageControl(T.C).OnContextPopup := @T.TabPopup;
        if (T.Win <> nil) and T.Win.Boot then
        begin
          TPageControl(T.C).OnChangeBounds := @T.Bounded;
          TPageControl(T.C).OnResize := @T.Bounded;
          T.GtkStyled := True;                 { GTK's style sheet takes its frame away }
        end;
      end;
    kTabSheet:
      begin
        {$IFDEF LCLwin32}
        if (T.Win <> nil) and T.Win.Boot then T.C := TBootSheet.Create(F) else
        {$ENDIF}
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
        { a popup menu is about the line under the mouse: it is chosen first }
        TTreeView(T.C).OnContextPopup := @T.TreePopup;
        TTreeView(T.C).OnSelectionChanged := @T.Select;
        TTreeView(T.C).OnClick := @T.Click;
        TTreeView(T.C).OnDblClick := @T.DblClick;
        Focuses(T);
      end;
    kPaintBox, kChart, kMapChart, kPlotChart:
      begin
        if T.Kind in [kChart, kMapChart, kPlotChart] then
        begin
          T.C := TPlot.Create(F);
          TPlot(T.C).Item := T;
        end
        else T.C := TPaintBox.Create(F);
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
    kSelectDirectoryDialog: T.C := TSelectDirectoryDialog.Create(F);
    kCodeEdit:
      begin
        {$IFDEF CODEEDIT}
        MakeCodeEdit(T, F);
        Focuses(T);
        {$ELSE}
        raise Exception.Create('a CodeEdit needs the library m9code, which the build scripts take when a module says Gui.Kind.CodeEdit');
        {$ENDIF}
      end;
    kToolBar:
      begin
        T.C := TToolBar.Create(F);
        TToolBar(T.C).Align := alNone;          { Gui places it, at the top or where the form says }
        TToolBar(T.C).AutoSize := False;
        TToolBar(T.C).ShowCaptions := True;
        TToolBar(T.C).Wrapable := False;
        TToolBar(T.C).EdgeBorders := [];
        TToolBar(T.C).ButtonHeight := 26;
        if (T.Win <> nil) and T.Win.Boot then
        begin                                  { Bootstrap's navbar: its ground, its links }
          TToolBar(T.C).ControlStyle := TToolBar(T.C).ControlStyle - [csParentBackground];
          TToolBar(T.C).Color := NavBg;
          TToolBar(T.C).Transparent := False;
          TToolBar(T.C).OnPaintButton := @T.NavButton;
          TToolBar(T.C).OnPaint := @T.NavPaint;
        end;
      end;
    kToolButton:
      begin
        T.C := TToolButton.Create(F);
        TToolButton(T.C).AutoSize := True;
        TToolButton(T.C).OnClick := @T.Click;
        TToolButton(T.C).Left := 100000;             { after the others }
        TToolButton(T.C).Parent := TToolBar(P.C);
      end;
    kStatusBar:
      begin
        T.C := TStatusLine.Create(F);
        TStatusLine(T.C).AutoSize := False;
{$IFNDEF LCLgtk3}
        TStatusLine(T.C).SimplePanel := True;
{$ENDIF}
      end;
    kProcess:
      begin
        T.C := TRunner.Create(F);
        TRunner(T.C).Item := T;
      end;
    kSurface:
      begin
        T.C := TSheet.CreateNew(F);
        TSheet(T.C).Item := T;
        TSheet(T.C).Design;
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
      if P.Kind = kSurface then T.Sheet := P else T.Sheet := P.Sheet;
      if T.Sheet = nil then Make(T, P)
      else
        try
          TSheet(T.Sheet.C).Making(True);
          Make(T, P);
        finally
          TSheet(T.Sheet.C).Making(False);
        end;
      if not (T.Kind in [kTabSheet, kToolButton]) then
        if T.Control <> nil then
        begin
          T.Control.Parent := TWinControl(P.C);
          Put(T, X, Y, W, H);
          if T.GtkStyled then StyleField(T);
          {$IFDEF LCLcocoa} if (T.Kind = kEdit) and not T.BootField then MacField(T); {$ENDIF}
          if T.Kind = kSurface then T.Control.Visible := True;    { a form is not, at first }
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
  if T.Kind in [kTabSheet, kToolButton] then Exit;    { what holds them sees to that }
  try
    Put(T, X, Y, W, H);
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
  {$IFDEF CODEEDIT} Row: Integer; {$ENDIF}
begin
  Result := True;
  if Prop = PClip then
  begin
    Clipboard.AsText := S;
    Exit;
  end;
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
  {$IFDEF CODEEDIT}
  if T.Kind = kCodeEdit then
    case Prop of
      PColors, PMarks, PShades:
        begin
          if Prop = PColors then InkOf(T).PutColors(S)
          else if Prop = PMarks then InkOf(T).PutMarks(S)
          else InkOf(T).PutShades(S);
          TSynEdit(T.C).Invalidate;
          Exit;
        end;
      PSelect:
        begin
          K := 1;
          I := NextNumber(S, K);
          J := NextNumber(S, K);
          Row := NextNumber(S, K);
          PutSelection(TSynEdit(T.C), I, J, Row, NextNumber(S, K));
          Exit;
        end;
    end;
  {$ENDIF}
  if (Prop = PInput) and (T.Kind = kProcess) then
  begin
    if not TRunner(T.C).Runs then Exit(False);
    if S = '' then TRunner(T.C).P.CloseInput
    else TRunner(T.C).P.Input.WriteBuffer(S[1], Length(S));
    Exit;
  end;
  if (Prop < 0) or (Prop > Ord(High(TProp))) then Exit(False);
  case TProp(Prop) of
    {$IFDEF CODEEDIT}
    pTip: if T.Kind = kCodeEdit then ShowTip(T, S) else Exit(False);
    pScheme:
      if (T.Kind <> kCodeEdit) or ((S <> '') and (S <> 'Classic')) then Exit(False)
      else begin InkOf(T).Scheme := S; InkOf(T).Colour(TSynEdit(T.C)); end;
    {$ENDIF}
    pSelText:
      {$IFDEF CODEEDIT} if T.Kind = kCodeEdit then TSynEdit(T.C).SelText := S else {$ENDIF}
      if T.C is TCustomEdit then TCustomEdit(T.C).SelText := S else Exit(False);
    pExecutable: if T.Kind = kProcess then TRunner(T.C).P.Executable := S else Exit(False);
    pParameters: if T.Kind = kProcess then PutLines(TRunner(T.C).P.Parameters, S) else Exit(False);
    pEnvironment: if T.Kind = kProcess then PutLines(TRunner(T.C).P.Environment, S) else Exit(False);
    pCurrentDirectory: if T.Kind = kProcess then TRunner(T.C).P.CurrentDirectory := S else Exit(False);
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
      else if T.Control <> nil then begin
        T.Control.Hint := S;
        { a hint that changes under the mouse (a map's marker) is shown anew }
        if T.Control.MouseInClient then begin
          Application.CancelHint;
          if S <> '' then Application.ActivateHint(Mouse.CursorPos);
        end;
      end
      else Exit(False);
    pTextHint:
      if T.Kind = kEdit then TEdit(T.C).TextHint := S else Exit(False);
    pItems:
      if T.Kind = kTreeView then PutTree(TTreeView(T.C), S)
      else if ListOf(T) <> nil then
      begin
        T.Quiet := True;
        try
          PutLines(ListOf(T), S);
          if T.Kind = kListBox then TListBox(T.C).ItemIndex := -1;     { nothing chosen, as before }
        finally
          T.Quiet := False;
        end;
      end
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
      if T.Kind = kMenuItem then TMenuItem(T.C).ShortCut := MenuKey(TextToShortCut(S))
      else if T.Kind = kAction then TAction(T.C).ShortCut := MenuKey(TextToShortCut(S))
      else Exit(False);
    pTitle:
      if T.C is TOpenDialog then TOpenDialog(T.C).Title := S else Exit(False);
    pFilter:
      if T.C is TOpenDialog then TOpenDialog(T.C).Filter := S else Exit(False);
    pDefaultExt:
      if T.C is TOpenDialog then TOpenDialog(T.C).DefaultExt := S else Exit(False);
    pInitialDir:  { the folder a file or folder dialog opens in }
      if T.C is TOpenDialog then TOpenDialog(T.C).InitialDir := SetDirSeparators(S) else Exit(False);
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
  else if Prop = PKey then S := Current.Key
  else if Prop = PClip then S := StringReplace(Clipboard.AsText, #13#10, #10, [rfReplaceAll])
  else if (Prop = POutput) and (T.Kind = kProcess) then S := TRunner(T.C).Given
  {$IFDEF CODEEDIT}
  else if (Prop = Ord(pSelText)) and (T.Kind = kCodeEdit) then S := StringReplace(TSynEdit(T.C).SelText, LineEnding, #10, [rfReplaceAll])
  {$ENDIF}
  else if (Prop = Ord(pSelText)) and (T.C is TCustomEdit) then S := TCustomEdit(T.C).SelText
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
    if (Prop = POutput) and (T.Kind = kProcess) then TRunner(T.C).Take;      { m9gui_str hands it over }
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

{ the keyboard for a control; the pages it stands on are turned to }
function PutFocus(T: TItem): Boolean;
var
  P, Has: TWinControl;
begin
  if not (T.C is TWinControl) or (T.Kind = kWindow) or (T.Sheet <> nil) then Exit(False);
  Result := True;
  if T.Kind = kSurface then Has := TSheet(T.C).Keys else Has := TWinControl(T.C);
  P := TWinControl(T.C).Parent;
  while P <> nil do
  begin
    if P is TTabSheet then TTabSheet(P).PageControl.ActivePage := TTabSheet(P);
    P := P.Parent;
  end;
  if TForm(T.Win.C).Visible and Has.CanFocus then Has.SetFocus
  else T.Win.Wanted := Has;
end;

{ Gui.Command, as if the user had done it: so the events come }
function PutCommand(T: TItem; V: LongInt): Boolean;
{$IFDEF CODEEDIT}
const
  Does: array[0..5] of TSynEditorCommand = (ecUndo, ecRedo, ecCut, ecCopy, ecPaste, ecSelectAll);
{$ENDIF}
begin
  Result := (V >= 0) and (V <= 5);
  if not Result then Exit;
  Setting := False;
  {$IFDEF CODEEDIT}
  if T.Kind = kCodeEdit then
  begin
    TSynEdit(T.C).CommandProcessor(Does[V], '', nil);
    Exit;
  end;
  {$ENDIF}
  if not (T.C is TCustomEdit) then Exit(False);
  case V of
    0: TCustomEdit(T.C).Undo;
    1: ;                         { the LCL's fields have none }
    2: TCustomEdit(T.C).CutToClipboard;
    3: TCustomEdit(T.C).CopyToClipboard;
    4: TCustomEdit(T.C).PasteFromClipboard;
    5: TCustomEdit(T.C).SelectAll;
  end;
end;

{ T, moved into O, and what stands in T: O's window's from now on }
procedure Rewin(T, O: TItem);
var
  W, X: TItem;
  K: Integer;
begin
  if O.Kind = kWindow then W := O else W := O.Win;
  T.Win := W;
  if not (T.C is TWinControl) then Exit;
  for K := 1 to Items.Count - 1 do
  begin
    X := TItem(Items[K]);
    if (X <> nil) and (X.Control <> nil) and TWinControl(T.C).ContainsControl(X.Control) then X.Win := W;
  end;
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
        if T.Kind = kProcess then
        begin
          TRunner(T.C).Start;
          Exit;
        end;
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
    PTogether:
      begin
        if not (T.C is TForm) then Exit(False);
        T.Together := V <> 0;
        TForm(T.C).OnActivate := @T.Activated;
        Exit;
      end;
    PStop:
      begin
        if T.Kind <> kProcess then Exit(False);
        TRunner(T.C).Stop;
        Exit;
      end;
    PFocus: Exit(PutFocus(T));
    PCommand: Exit(PutCommand(T, V));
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
      {$IFDEF CODEEDIT}
      else if T.Kind = kCodeEdit then
      begin
        { SynEdit's own wrapping (Lazarus 4): long lines go on below, as
          they do in a memo; the assistant's conversation }
        if (V <> 0) and (T.Wrapper = nil) then T.Wrapper := TLazSynEditLineWrapPlugin.Create(TSynEdit(T.C))
        else if (V = 0) and (T.Wrapper <> nil) then FreeAndNil(T.Wrapper);
        if V <> 0 then TSynEdit(T.C).ScrollBars := ssAutoVertical else TSynEdit(T.C).ScrollBars := ssAutoBoth;
        { wrapped text is for reading: no line numbers beside it }
        TSynEdit(T.C).Gutter.Visible := V = 0;
      end
      {$ENDIF}
      else Exit(False);
    pAutoSize: if not (T.Kind in [kLabel, kButton, kCheckBox, kRadioButton]) then Exit(False);   { Gui does it }
    pReadOnly:
      case T.Kind of
        kEdit: TEdit(T.C).ReadOnly := V <> 0;
        kMemo: TMemo(T.C).ReadOnly := V <> 0;
        kSpinEdit: TSpinEdit(T.C).ReadOnly := V <> 0;
        kDateEdit: TDateEdit(T.C).ReadOnly := V <> 0;
        {$IFDEF CODEEDIT} kCodeEdit: TSynEdit(T.C).ReadOnly := V <> 0; {$ENDIF}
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
    pDefault:
      if T.Kind <> kButton then Exit(False)
      else if T.C is TButton then TButton(T.C).Default := V <> 0
      else if GetParentForm(T.Control) = nil then Exit(False)
      else if V <> 0 then GetParentForm(T.Control).DefaultControl := T.Control
      else if GetParentForm(T.Control).DefaultControl = T.Control then GetParentForm(T.Control).DefaultControl := nil;
    pCancel:
      if T.Kind <> kButton then Exit(False)
      else if T.C is TButton then TButton(T.C).Cancel := V <> 0
      else if GetParentForm(T.Control) = nil then Exit(False)
      else if V <> 0 then GetParentForm(T.Control).CancelControl := T.Control
      else if GetParentForm(T.Control).CancelControl = T.Control then GetParentForm(T.Control).CancelControl := nil;
    pBevelOuter:
      if (T.Kind = kPanel) and (V >= 0) and (V <= 2) then TPanel(T.C).BevelOuter := Bevels[V] else Exit(False);
    pStyle:
      if T.Kind <> kWindow then Exit(False)
      else
      begin
        T.Boot := V = 1;
        if T.Boot then TForm(T.C).Color := BootBody else TForm(T.C).Color := clDefault;
        if T.Boot then TForm(T.C).OnPaint := @T.Body else TForm(T.C).OnPaint := nil;
      end;
    pVariant: if T.Kind in [kButton, kAlert, kBadge] then begin T.Variant := V; T.Control.Invalidate; end else Exit(False);
    pDismissible: if T.Kind = kAlert then begin T.Dismiss := V <> 0; T.Control.Invalidate; end else Exit(False);
    pSize:
      if not (T.Kind in [kButton, kEdit, kMemo, kComboBox, kSpinEdit, kDateEdit]) or (V < 0) or (V > 2) then Exit(False)
      else
      begin                                    { the text at Bootstrap's .875 and 1.25 of the normal 13 pixels }
        T.Size := V;
        case V of
          0: T.Control.Font.Height := 0;
          1: T.Control.Font.Height := -11;
          2: T.Control.Font.Height := -16;
        end;
        T.Control.Invalidate;
      end;
    pOutline: if T.Kind = kButton then begin T.Outline := V <> 0; T.Control.Invalidate; end else Exit(False);
    pChecked:
      case T.Kind of
        kCheckBox, kRadioButton:
          if T.C is TBootCheck then TBootCheck(T.C).Checked := V <> 0
          else if T.Kind = kCheckBox then TCheckBox(T.C).Checked := V <> 0
          else TRadioButton(T.C).Checked := V <> 0;
        kMenuItem: TMenuItem(T.C).Checked := V <> 0;
        kAction: TAction(T.C).Checked := V <> 0;
        kToolButton: TToolButton(T.C).Down := V <> 0;
      else
        Exit(False);
      end;
    pItemIndex:
      case T.Kind of
        kComboBox: TComboBox(T.C).ItemIndex := Min(V, TComboBox(T.C).Items.Count - 1);
        kListBox:
          begin
            T.Quiet := True;
            try
              TListBox(T.C).ItemIndex := Min(V, TListBox(T.C).Items.Count - 1);
            finally
              T.Quiet := False;
            end;
          end;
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
        kProgressBar: if T.C is TBootProgress then TBootProgress(T.C).Min := V else TProgressBar(T.C).Min := V;
        kTrackBar: TTrackBar(T.C).Min := V;
      else
        Exit(False);
      end;
    pMaxValue:
      case T.Kind of
        kSpinEdit: TSpinEdit(T.C).MaxValue := V;
        kProgressBar: if T.C is TBootProgress then TBootProgress(T.C).Max := V else TProgressBar(T.C).Max := V;
        kTrackBar: TTrackBar(T.C).Max := V;
      else
        Exit(False);
      end;
    pValue:
      case T.Kind of
        kSpinEdit: TSpinEdit(T.C).Value := V;
        kProgressBar: if T.C is TBootProgress then TBootProgress(T.C).Position := V else TProgressBar(T.C).Position := V;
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
        if TPageControl(T.C).HandleAllocated then RepageLater(TForm(T.Win.C));
        if T.Strip <> nil then T.Strip.Invalidate;
      end;
    pColCount, pRowCount, pFixedCols, pFixedRows, pDefaultColWidth, pEditing, pRow, pCol:
      begin
        {$IFDEF CODEEDIT}
        if (T.Kind = kCodeEdit) and (TProp(Prop) in [pRow, pCol]) then
        begin
          with TSynEdit(T.C) do
            if TProp(Prop) = pRow then PutSelection(TSynEdit(T.C), V, 1, V, 1)
            else PutSelection(TSynEdit(T.C), CaretY, V, CaretY, V);
          Exit;
        end;
        {$ENDIF}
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
    {$IFDEF CODEEDIT}
    pModified:
      begin
        if T.Kind <> kCodeEdit then Exit(False);
        TSynEdit(T.C).Modified := V <> 0;
        if V = 0 then TSynEdit(T.C).MarkTextAsSaved;
      end;
    {$ENDIF}
    { a window's place on the screen and its size }
    { a window placed by the program stays there: centred (poScreenCenter,
      poMainFormCenter) it would be centred again when it is shown, as
      Win32 and Cocoa do }
    pWindowLeft: if T.Kind = kWindow then begin TForm(T.C).Position := poDesigned; TForm(T.C).Left := V; end else Exit(False);
    pWindowTop: if T.Kind = kWindow then begin TForm(T.C).Position := poDesigned; TForm(T.C).Top := V; end else Exit(False);
    pWindowWidth: if T.Kind = kWindow then begin T.Sized := True; TForm(T.C).Width := V; end else Exit(False);
    pWindowHeight: if T.Kind = kWindow then begin T.Sized := True; TForm(T.C).Height := V; end else Exit(False);
    { a control moved into another window or a control that holds others
      (docking): it and what stands in it are that window's from now on }
    pParent:
      begin
        O := ItemAt(V);
        if (O = nil) or (T.Control = nil) or (T.Kind = kWindow) or not (O.C is TWinControl) then Exit(False);
        T.Control.Parent := TWinControl(O.C);
        Rewin(T, O);
      end;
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

{ the control of ours that has the keyboard, or one it stands in: 0 when
  none has it }
function Focused: LongInt;
var
  C: TControl;
  K: Integer;
begin
  Result := 0;
  C := Screen.ActiveControl;
  while C <> nil do
  begin
    for K := 1 to Items.Count - 1 do
      if (Items[K] <> nil) and (TItem(Items[K]).C = C) then Exit(K);
    C := C.Parent;
  end;
end;

{ where a window is on the screen: GTK 3's own word for it, which a move
  by the user (or a window manager) changes and the form's Left and Top
  do not follow; the form's elsewhere }
function WindowAt(T: TItem): TPoint;
{$IFDEF LCLgtk3}
var
  X, Y: gint;
{$ENDIF}
begin
  Result := Point(TForm(T.C).Left, TForm(T.C).Top);
  {$IFDEF LCLgtk3}
  if TForm(T.C).HandleAllocated then
  begin
    X := 0; Y := 0;
    PGtkWindow(TGtk3Widget(TForm(T.C).Handle).Widget)^.get_position(@X, @Y);
    Result := Point(X, Y);
  end;
  {$ENDIF}
end;

function GetInt(T: TItem; Prop, I: LongInt): LongInt;
var
  W, H: Integer;
begin
  Result := NoValue;
  case Prop of
    PFocus: Exit(Focused);
    PMoved, PMouseX: Exit(Current.X);
    PMouseY: Exit(Current.Y);
    PMouseButton: Exit(Current.Button);
    PGrip: Exit(Current.Grip);
    PDark: Exit(Ord(Dark));
    PInsideX: Exit(InsideOf(T).X);
    PInsideY: Exit(InsideOf(T).Y);
    PTab: Exit(PageAt(T, I and $7FFF, I shr 15));
    PWantW, PWantH:
      begin
        if T.Control = nil then Exit;
        Want(T, I, W, H);
        if Prop = PWantW then Exit(W) else Exit(H);
      end;
  end;
  if (Prop < 0) or (Prop > Ord(High(TProp))) then Exit;
  case TProp(Prop) of
    pStyle: if T.Kind = kWindow then Result := Ord(T.Boot);
    pVariant: if T.Kind in [kButton, kAlert, kBadge] then Result := T.Variant;
    pDismissible: if T.Kind = kAlert then Result := Ord(T.Dismiss);
    pSize: if T.Kind in [kButton, kEdit, kMemo, kComboBox, kSpinEdit, kDateEdit] then Result := T.Size;
    pOutline: if T.Kind = kButton then Result := Ord(T.Outline);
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
        kCheckBox, kRadioButton: Result := Ord(IsChecked(T));
        kMenuItem: Result := Ord(TMenuItem(T.C).Checked);
        kAction: Result := Ord(TAction(T.C).Checked);
        kToolButton: Result := Ord(TToolButton(T.C).Down);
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
        kProgressBar: if T.C is TBootProgress then Result := TBootProgress(T.C).Min else Result := TProgressBar(T.C).Min;
        kTrackBar: Result := TTrackBar(T.C).Min;
      end;
    pMaxValue:
      case T.Kind of
        kSpinEdit: Result := TSpinEdit(T.C).MaxValue;
        kProgressBar: if T.C is TBootProgress then Result := TBootProgress(T.C).Max else Result := TProgressBar(T.C).Max;
        kTrackBar: Result := TTrackBar(T.C).Max;
      end;
    pValue:
      case T.Kind of
        kSpinEdit: Result := TSpinEdit(T.C).Value;
        kProgressBar: if T.C is TBootProgress then Result := TBootProgress(T.C).Position else Result := TProgressBar(T.C).Position;
        kTrackBar: Result := TTrackBar(T.C).Position;
      end;
    pActivePage:
      if T.Kind = kPageControl then
      begin
        Result := 0;
        for W := 1 to Items.Count - 1 do
          if (Items[W] <> nil) and (TItem(Items[W]).C = TPageControl(T.C).ActivePage) then Result := W;
      end;
    pColCount: if T.Kind = kStringGrid then Result := TStringGrid(T.C).ColCount;
    pRowCount: if T.Kind = kStringGrid then Result := TStringGrid(T.C).RowCount;
    pRow:
      if T.Kind = kStringGrid then Result := TStringGrid(T.C).Row
      {$IFDEF CODEEDIT} else if T.Kind = kCodeEdit then Result := TSynEdit(T.C).CaretY {$ENDIF};
    pCol:
      if T.Kind = kStringGrid then Result := TStringGrid(T.C).Col
      {$IFDEF CODEEDIT} else if T.Kind = kCodeEdit then Result := ToColumn(TSynEdit(T.C), TSynEdit(T.C).LogicalCaretXY) {$ENDIF};
    { a CodeEdit's: how many characters a line shows, for a program that
      breaks its own lines (the assistant's hanging indent) }
    pColumns:
      {$IFDEF CODEEDIT} if T.Kind = kCodeEdit then Result := TSynEdit(T.C).CharsInWindow {$ENDIF};
    { the control, or the window, the control stands in now }
    pParent:
      if (T.Control <> nil) and (T.Control.Parent <> nil) then
        for W := 0 to Items.Count - 1 do
          if (Items[W] <> nil) and (TItem(Items[W]).C = T.Control.Parent) then Result := W;
    pWindowLeft: if T.Kind = kWindow then Result := WindowAt(T).X;
    pWindowTop: if T.Kind = kWindow then Result := WindowAt(T).Y;
    pWindowWidth: if T.Kind = kWindow then Result := TForm(T.C).Width;
    pWindowHeight: if T.Kind = kWindow then Result := TForm(T.C).Height;
    { the screens there are, each's work area (without the task bar) }
    pScreenCount: Result := Screen.MonitorCount;
    pScreenLeft: if (I >= 0) and (I < Screen.MonitorCount) then Result := Screen.Monitors[I].WorkareaRect.Left;
    pScreenTop: if (I >= 0) and (I < Screen.MonitorCount) then Result := Screen.Monitors[I].WorkareaRect.Top;
    pScreenWidth:
      if (I >= 0) and (I < Screen.MonitorCount) then
        Result := Screen.Monitors[I].WorkareaRect.Right - Screen.Monitors[I].WorkareaRect.Left;
    pScreenHeight:
      if (I >= 0) and (I < Screen.MonitorCount) then
        Result := Screen.Monitors[I].WorkareaRect.Bottom - Screen.Monitors[I].WorkareaRect.Top;
    {$IFDEF CODEEDIT}
    pModified: if T.Kind = kCodeEdit then Result := Ord(TSynEdit(T.C).Modified);
    {$IFDEF CODEEDIT} pTip: if T.Kind = kCodeEdit then Result := Ord(Hovered = T); {$ENDIF}
    {$ENDIF}
    pExitCode: if T.Kind = kProcess then Result := TRunner(T.C).Code;
    pInterval: if T.Kind = kTimer then Result := TTimer(T.C).Interval;
  end;
end;

function m9gui_set_int(Control, Prop, I, V: LongInt): LongInt; cdecl;
var
  T: TItem;
  K: Integer;
  Old: TIDesigner;
begin
  Result := -1;
  T := ItemAt(Control);
  if T = nil then Exit;
  Setting := True;
  try
    try
      if Prop = PRemove then
      begin
        { its number is not used again }
        if T.Kind = kWindow then Exit;
        Items[Control] := nil;
        if (T.Win.Wanted <> nil) and ((T.Win.Wanted = T.C) or (T.Kind = kSurface)) then T.Win.Wanted := nil;
        if T.Kind = kSurface then
        begin
          with TSheet(T.C) do
          begin
            Keys.Free;
            Glass.Free;
            for K := 0 to 11 do Grips[K].Free;
            if Corners <> nil then begin for K := 0 to Corners.Count - 1 do TGrip(Corners[K]).Free; FreeAndNil(Corners) end;
          end;
          Old := TSheet(T.C).Designer;
          TSheet(T.C).Designer := nil;
          Old.Free;
        end;
        {$IFDEF LCLgtk3}
        { A widget is hidden first, so that gtk moves the focus away from
          it or from what is inside (a combo's own button): freed with the
          focus, the window draws no more. }
        if T.C is TWinControl then TWinControl(T.C).Hide;
        {$ENDIF}
        T.C.Free;
        T.Picture.Free;
        T.Free;
        Exit(0);
      end;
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
type
  TCorners = array of TPoint;

{ the corners of a polygon, written x,y x,y ... }
function PointsOf(const S: string): TCorners;
var
  L: TStringList;
  I, C: Integer;
begin
  L := TStringList.Create;
  try
    L.Delimiter := ' ';
    L.StrictDelimiter := True;
    L.DelimitedText := Trim(S);
    SetLength(Result, L.Count);
    for I := 0 to L.Count - 1 do
    begin
      C := Pos(',', L[I]);
      Result[I].X := StrToIntDef(Copy(L[I], 1, C - 1), 0);
      Result[I].Y := StrToIntDef(Copy(L[I], C + 1, MaxInt), 0);
    end;
  finally
    L.Free;
  end;
end;

{ a picture of W by H pixels, three bytes each, rows from the top, at X, Y }
procedure DrawPixels(C: TCanvas; X, Y, W, H: LongInt; P: PByte; N: LongInt);
var
  Img: TLazIntfImage;
  B: TBitmap;
  I, J: Integer;
  F: TFPColor;
begin
  if (W <= 0) or (H <= 0) or (N < 3 * W * H) then Exit;
  Img := TLazIntfImage.Create(W, H, [riqfRGB, riqfAlpha]);   { opaque: without alpha GTK 3 draws it washed out }
  B := TBitmap.Create;
  try
    F.Alpha := $FFFF;
    for J := 0 to H - 1 do
      for I := 0 to W - 1 do
      begin
        F.Red := P[0] * 257; F.Green := P[1] * 257; F.Blue := P[2] * 257;
        Img.Colors[I, J] := F;
        Inc(P, 3);
      end;
    B.LoadFromIntfImage(Img);
    C.Draw(X, Y, B);
  finally
    B.Free;
    Img.Free;
  end;
end;

function m9gui_draw(Control, What, X1, Y1, X2, Y2: LongInt; Text: PChar; N: LongInt): LongInt; cdecl;
var
  T: TItem;
  S: string;
  Old: TBrushStyle;
begin
  Result := -1;
  T := ItemAt(Control);
  if T = nil then Exit;
  if (What = DFrame) and (T.Kind = kSurface) then
  begin
    TSheet(T.C).Frame(X1, Y1, X2, Y2, N);
    Exit(0);
  end;
  if (What = DMarks) and (T.Kind = kSurface) then
  begin
    TSheet(T.C).Marks(TextOf(Text, N));
    Exit(0);
  end;
  if not (T.C is TPaintBox) then Exit;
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
      { the control's own colour, else the desktop's text colour as it is
        now: a bitmap's default is black, unread on a dark window }
      if T.Picture.Canvas.Font.Color = clDefault then T.Picture.Canvas.Font.Color := ColorToRGB(clWindowText);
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
    if What = DSvg then Exit(-1);      { no SVG here: Gui's PlotChart draws its pixels }
    if What = DPixels then
    begin
      DrawPixels(T.Picture.Canvas, X1, Y1, X2, Y2, PByte(Text), N);
      Exit(0);
    end;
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
        DPolygon: Polygon(PointsOf(S));
        DPolyline: Polyline(PointsOf(S));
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
{ Windows shows the page in front of a tab control only half when its
  window is first seen: its fields, not its own surface, so its labels are
  not drawn, and it is never hidden after: its fields stay in sight on the
  other pages (the chart editor, 2026-12-27).  A click on a tab puts it
  right, and a page chosen by the program does not: so once the window
  has been shown, after the program chose a page, and after every change
  of page (a page set right here is then not hidden by a click), they are set
  as a click leaves them, by Windows itself: the chosen one shown and on
  top, the others hidden. }
procedure Repage(C: TWinControl);
var
  I: Integer;
  P: TTabSheet;
begin
  {$IFDEF LCLwin32}
  if C is TPageControl then
    for I := 0 to TPageControl(C).PageCount - 1 do
    begin
      P := TPageControl(C).Pages[I];
      if not P.HandleAllocated then Continue;
      if P = TPageControl(C).ActivePage then
      begin
        LCLIntf.ShowWindow(P.Handle, SW_SHOW);
        P.BringToFront;
        P.Invalidate;
      end
      else LCLIntf.ShowWindow(P.Handle, SW_HIDE);
    end;
  for I := 0 to C.ControlCount - 1 do
    if C.Controls[I] is TWinControl then Repage(TWinControl(C.Controls[I]));
  {$ENDIF}
end;

type
  TRepager = class
    procedure Go(Data: PtrInt);
  end;

var
  Repager: TRepager = nil;

procedure TRepager.Go(Data: PtrInt);
var
  I: Integer;
begin
  for I := 0 to Screen.FormCount - 1 do       { the window, if it is still there }
    if PtrInt(Screen.Forms[I]) = Data then Repage(Screen.Forms[I]);
end;

{ Repage(F) once the window's showing is done }
procedure RepageLater(F: TForm);
begin
  {$IFDEF LCLwin32}
  if Repager = nil then Repager := TRepager.Create;
  Application.QueueAsyncCall(@Repager.Go, PtrInt(F));
  {$ENDIF}
end;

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
    if What = WForce then
    begin
      T.Leaving := True;
      try
        if F.Visible then F.Close;
      finally
        T.Leaving := False;
      end;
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
    if T.Wanted <> nil then F.ActiveControl := T.Wanted;
    T.Wanted := nil;
    Fresh(T);
    if What = WModal then
    begin
      if WidgetSet.GetLCLCapability(lcModalWindow) = LCL_CAPABILITY_NO then T.Disabled := Screen.DisableForms(F);
      T.Modal := True;
    end;
    F.Show;
    {$IFDEF LCLcocoa} MacFields(False); {$ENDIF}
    RepageLater(F);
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
var
  Inside: TRect;
  I: Integer;
begin
  Result := -1;
  if Form = nil then Exit;
  try
    Fresh(ItemAt(0));
    if ItemAt(0).Wanted <> nil then Form.ActiveControl := ItemAt(0).Wanted;
    ItemAt(0).Wanted := nil;
    {$IFDEF LCLgtk3}
    { The menu bar came after the size was set and takes its height from
      the inside, which LCL does not see in what it remembers.  So the
      widget set is asked, and the window made larger by what is missing.
      Not when the program gave the window its size (a layout put back):
      that size is the one it had, menu and all. }
    if not ItemAt(0).Sized and LCLIntf.GetClientRect(Form.Handle, Inside) then
      Form.SetBounds(Form.Left, Form.Top,
        Form.Width + ItemAt(0).Wide - Inside.Right,
        Form.Height + ItemAt(0).High - Inside.Bottom);
    {$ENDIF}
    Form.Show;
    {$IFDEF LCLcocoa} MacFields(False); {$ENDIF}
    RepageLater(Form);
    { a colour given before there was a widget is not drawn by GTK 3: the
      Bootstrap body is given again to the window that is seen }
    if ItemAt(0).Boot then begin Form.Color := clDefault; Form.Color := BootBody; end;
    { the LCL makes a field's widget anew after it was added: the style
      class goes on the one that is seen (and by the watch, on a field of a
      window shown later) }
    for I := 0 to Items.Count - 1 do
      if (Items[I] <> nil) and TItem(Items[I]).GtkStyled then StyleField(TItem(Items[I]));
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

{$IFDEF DARWIN}
{ A library on macOS is given no environment by Free Pascal: envp stays nil,
  so GetEnvironmentVariable answered '' and a program it started (the IDE's
  build) had none of ours, no M9C and no PATH.  libc has it. }
function NSGetEnviron: PPPChar; cdecl; external 'c' name '_NSGetEnviron';
{$ENDIF}

exports
  m9gui_open, m9gui_add, m9gui_bounds, m9gui_width, m9gui_height, m9gui_set_str, m9gui_str_len, m9gui_str,
  m9gui_set_int, m9gui_int, m9gui_draw, m9gui_window, m9gui_show, m9gui_next, m9gui_park;

begin
  {$IFDEF DARWIN}
  if envp = nil then envp := NSGetEnviron^;
  {$ENDIF}
  NumbersInC;
end.
