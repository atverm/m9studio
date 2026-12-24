program oracle;

{ oracle records what the LCL does with random forms, for LayoutTest.
  Run it as test/lcl/record.sh does; test/lcl/layout.txt is its answer.

    form N W H                 N controls in a parent drawn W by H
    c PARENT ALIGN ANCHORS X Y W H  L T R B  MINW MINH MAXW MAXH  HIDDEN  one each
    t K SIDE TO AT             control K's anchor SIDE (0 left 1 top 2 right
                               3 bottom) is tied to control TO, or 0 for the
                               parent: AT 0 first 1 last 2 center
    at W H                     the parent is now W by H
    r X Y W H                  each control's place, in the same order

  PARENT is 0 for the outer one, or the number of an earlier control.
  ALIGN counts None Top Bottom Left Right Client; ANCHORS adds 1 for
  left, 2 top, 4 right, 8 bottom.  The parent and the controls are
  TPanels without a bevel, so that nothing but the layout is measured.
  The limits are the effective ones: GTK 2 gives every control a least
  size of 1 by 1, where Windows gives none.

  The LCL has no answer for some forms: two controls on one edge change
  places at every try, until it raises ELayoutException.  Those are
  left out and counted, on the last line:

    left M                     forms the LCL could not lay out }

{$mode objfpc}{$H+}
uses
  SysUtils, Interfaces, Forms, Controls, ExtCtrls, Classes;

const
  Aligns: array[0..5] of TAlign = (alNone, alTop, alBottom, alLeft, alRight, alClient);

var
  Form: TForm;
  Root: TPanel;
  C: array of TPanel;
  Pa: array of Integer;
  N, I, J, K, T, Q, W, H, Al, An, X, Y, CW, CH, MinW, MinH, MaxW, MaxH: Integer;
  Anchors: TAnchors;
  Kind: TAnchorKind;
  Order: array of Integer;     { a tie goes to an earlier one in it: no circles }
  Text: string;
  Left: Integer = 0;

procedure Say(const Parts: array of const);
var
  J: Integer;
begin
  for J := 0 to High(Parts) do
    if Parts[J].VType = vtInteger then Text := Text + IntToStr(Parts[J].VInteger)
    else if Parts[J].VType = vtInt64 then Text := Text + IntToStr(Parts[J].VInt64^)
    else if Parts[J].VType = vtChar then Text := Text + Parts[J].VChar
    else Text := Text + AnsiString(Parts[J].VAnsiString);
  Text := Text + LineEnding;
end;

procedure Tell;
var
  J: Integer;
begin
  Say(['at ', Root.ClientWidth, ' ', Root.ClientHeight]);
  for J := 0 to N - 1 do
    Say(['r ', C[J].Left, ' ', C[J].Top, ' ', C[J].Width, ' ', C[J].Height]);
end;

function Some(OneIn, Most: Integer): Integer;
begin
  if Random(OneIn) = 0 then Result := Random(Most) + 1 else Result := 0;
end;

begin
  RandSeed := 20261224;
  Application.Initialize;
  for K := 1 to 1000 do
  begin
    { a window of its own: a form given up on is not used again }
    Form := TForm.CreateNew(Application);
    Form.SetBounds(0, 0, 1000, 800);
    Form.Show;
    W := 200 + Random(400);
    H := 150 + Random(300);
    N := 1 + Random(7);
    Root := TPanel.Create(Form);
    Root.BevelOuter := bvNone;
    Root.SetBounds(0, 0, W, H);
    Root.Parent := Form;
    SetLength(C, N);
    SetLength(Pa, N);
    Text := '';
    Say(['form ', N, ' ', W, ' ', H]);
    Root.DisableAlign;
    for I := 0 to N - 1 do
    begin
      Al := Random(8); if Al > 5 then Al := 0;
      An := Random(16);
      { a coarse grid in every other form, for controls at one place:
        which goes first is then the LCL's history }
      if K mod 2 = 0 then begin X := Random(3) * 10; Y := Random(3) * 10 end
      else begin X := Random(W div 2); Y := Random(H div 2) end;
      CW := 10 * (1 + Random(12)); CH := 10 * (1 + Random(6));
      if K mod 2 = 0 then begin CW := 10 * (1 + Random(3)); CH := 10 * (1 + Random(3)) end;
      C[I] := TPanel.Create(Form);
      C[I].BevelOuter := bvNone;
      Pa[I] := 0;
      if (I > 0) and (K mod 3 = 0) and (Random(2) = 0) then Pa[I] := Random(I) + 1;
      if Pa[I] = 0 then C[I].Parent := Root else C[I].Parent := C[Pa[I] - 1];
      C[I].SetBounds(X, Y, CW, CH);
      if Al = 0 then
      begin
        Anchors := [];
        if An and 1 <> 0 then Include(Anchors, akLeft);
        if An and 2 <> 0 then Include(Anchors, akTop);
        if An and 4 <> 0 then Include(Anchors, akRight);
        if An and 8 <> 0 then Include(Anchors, akBottom);
        C[I].Anchors := Anchors;
      end
      else
      begin
        An := 0;
        C[I].Align := Aligns[Al];
      end;
      C[I].BorderSpacing.Left := Some(3, 12);
      C[I].BorderSpacing.Top := Some(3, 12);
      C[I].BorderSpacing.Right := Some(3, 12);
      C[I].BorderSpacing.Bottom := Some(3, 12);
      MinW := 0; MinH := 0; MaxW := 0; MaxH := 0;
      { limits around the drawn size, so that drawing it is allowed }
      if Random(5) = 0 then MinW := 1 + Random(CW);
      if Random(5) = 0 then MinH := 1 + Random(CH);
      if Random(5) = 0 then MaxW := CW + Random(150);
      if Random(5) = 0 then MaxH := CH + Random(150);
      C[I].Constraints.MinWidth := MinW;
      C[I].Constraints.MinHeight := MinH;
      C[I].Constraints.MaxWidth := MaxW;
      C[I].Constraints.MaxHeight := MaxH;
    end;
    { ties, in the last 600 }
    if K > 400 then
    begin
      SetLength(Order, N);
      for I := 0 to N - 1 do
      begin
        J := Random(I + 1);
        Order[I] := Order[J];
        Order[J] := I;
      end;
      for I := 0 to N - 1 do
        if C[Order[I]].Align = alNone then
          for Kind := Low(TAnchorKind) to High(TAnchorKind) do
            if (Kind in C[Order[I]].Anchors) and (Random(3) > 0) then
            begin
              J := Random(I + 1);
              if J = I then
                C[Order[I]].AnchorSide[Kind].Control := C[Order[I]].Parent
              else if C[Order[J]].Parent = C[Order[I]].Parent then
                C[Order[I]].AnchorSide[Kind].Control := C[Order[J]];
              if C[Order[I]].AnchorSide[Kind].Control <> nil then
              begin
                Q := Random(7);
                if Q > 2 then Q := Q mod 2;
                { a centre and the opposite side as well: where the control
                  goes then depends on its width, and that on where it
                  goes, and the LCL's answer on what it did before }
                if (Q = 2) and (OppositeAnchor[Kind] in C[Order[I]].Anchors) then Q := 0;
                C[Order[I]].AnchorSide[Kind].Side := TAnchorSideReference(Q);
              end;
            end;
      for I := 0 to N - 1 do if Random(6) = 0 then C[I].Visible := False;
    end;
    try
    Root.EnableAlign;
    for I := 0 to N - 1 do with C[I] do
    begin
      An := 0;
      if Align = alNone then
        An := Ord(akLeft in Anchors) + 2 * Ord(akTop in Anchors)
              + 4 * Ord(akRight in Anchors) + 8 * Ord(akBottom in Anchors);
      Al := 0;
      while Aligns[Al] <> Align do Inc(Al);
      Say(['c ', Pa[I], ' ', Al, ' ', An, ' ', BaseBounds.Left, ' ', BaseBounds.Top,
              ' ', BaseBounds.Right - BaseBounds.Left, ' ', BaseBounds.Bottom - BaseBounds.Top,
              '  ', BorderSpacing.Left, ' ', BorderSpacing.Top,
              ' ', BorderSpacing.Right, ' ', BorderSpacing.Bottom,
              '  ', Constraints.EffectiveMinWidth, ' ', Constraints.EffectiveMinHeight,
              ' ', Constraints.EffectiveMaxWidth, ' ', Constraints.EffectiveMaxHeight,
              '  ', 1 - Ord(Visible)]);
    end;
    for I := 0 to N - 1 do
      for Kind := Low(TAnchorKind) to High(TAnchorKind) do
        if (Kind in C[I].Anchors) and (C[I].AnchorSide[Kind].Control <> nil) then
        begin
          Q := 0;
          for J := 0 to N - 1 do if C[I].AnchorSide[Kind].Control = C[J] then Q := J + 1;
          if C[I].AnchorSide[Kind].Control = C[I].Parent then Q := 0;
          case Kind of akLeft: J := 0; akTop: J := 1; akRight: J := 2; akBottom: J := 3; end;
          Say(['t ', I + 1, ' ', J, ' ', Q, ' ', Ord(C[I].AnchorSide[Kind].Side)]);
        end;
    Tell;
    for T := 1 to 4 do
    begin
      { larger, smaller, and small enough that things run out of room }
      case T of
        1: Root.SetBounds(0, 0, W + Random(300), H + Random(200));
        2: Root.SetBounds(0, 0, W div 2 + Random(W div 2), H div 2 + Random(H div 2));
        3: Root.SetBounds(0, 0, 20 + Random(80), 20 + Random(80));
        4: Root.SetBounds(0, 0, W, H);
      end;
      Tell;
    end;
    Write(Text);
    except
      on ELayoutException do Inc(Left);
    end;
    Form.Hide;
  end;
  WriteLn('left ', Left);
end.
