unit station;

{$mode objfpc}{$H+}

interface

implementation

{$R *.lfm}

procedure TStation_Form.FormCreate(Sender: TObject);
begin
  Caption := 'made';   (* by hand *)
end;

procedure TStation_Form.Ok_Click(Sender: TObject);
  procedure Inner;
  begin
  end;
begin
  { nothing yet }
  Inner;
end;

procedure TStation_Form.NameEditChange(Sender: TObject);
begin
end;

end.
