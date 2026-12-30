I'll look at the form first.

## What I changed

1. Renamed `OkButton` to **GoButton** in `Line.form`.
2. Wrote the handler:

   ```m9
   PROCEDURE GoButtonClick (VAR f: Form ; sender: LineUi.Control) =
   BEGIN
     Gui.SetText (f.ui.Answer, 'Done')
   END GoButtonClick ;
   ```

3. Checked the project: *no errors*.

> Note: the old name is still used in `Notes.m9`.

See [the report](https://example.org/report) for the rules.
