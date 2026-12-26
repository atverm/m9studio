# A look like Bootstrap

A plan. A form can choose Bootstrap's look instead of the system's: its
colours, rounded corners, buttons in variants, form fields with a focus
ring, and a few components Bootstrap has and the LCL does not. The same
form looks the same on the desktop and in a page.

## What a user writes

```
form Order
  Caption = 'Order'
  Style = Bootstrap
  Button Save
    Caption = 'Save'
    Variant = Primary
  end
  Button Cancel
    Caption = 'Cancel'
    Variant = Secondary
    Outline = TRUE
  end
  Alert Saved
    Caption = 'The order is saved.'
    Variant = Success
  end
end
```

- `Style` on the form: `Native`, the default and what there is now, or
  `Bootstrap`.
- `Variant` on what can have one: `Primary`, `Secondary`, `Success`,
  `Danger`, `Warning`, `Info`, `Light`, `Dark`, and `Link` for a
  button. `Outline` for a button; `Size` (`Small`, `Normal`, `Large`)
  for buttons and fields.
- These go in `Catalog` like every property, so the inspector shows
  them and the import leaves them out: a Lazarus form has no such
  thing.

## How

### Lookalike, not Bootstrap itself

The look is made by the Studio's own style sheet and drawing, with
Bootstrap 5.3's values: its colours for each variant, light and dark,
its radius, borders, padding, focus ring, and disabled, hover and
pressed states. Bootstrap's own CSS is not in programs. It expects its
own markup, and it would be a second style sheet beside `gui.css` to
fight. It is MIT-licensed, so it can be the oracle of the tests (below).

### In a page

Easy: the controls are HTML already. A form with `Style = Bootstrap`
gets a class, each control its variant, and `web/bootstrap.css` (ours)
holds Bootstrap's values as `--bs-*` variables, with its dark colours
under `prefers-color-scheme: dark`.

### On the desktop

Hard, and most of the work. GTK, Windows and Cocoa draw their own
buttons and fields, and ignore a colour set on a button. So the controls
of a Bootstrap form are drawn by the Studio, in `native/m9gui.lpr`:

- **Button**: a control that paints a rounded rectangle in the variant's
  colours, in its states, and has the keyboard as a button does: Space
  and Enter, Default and Cancel, focus with Tab.
- **Edit, Memo, SpinEdit, DateEdit**: the system's text field without its
  border, inside a frame the Studio draws, with Bootstrap's focus ring.
  The typing, the cursor and the clipboard stay the system's.
- **CheckBox, RadioButton**: drawn, as Bootstrap's `form-check`.
- **ComboBox, ListBox, StringGrid, TreeView**: the system's, with a drawn
  border and Bootstrap's colours where the system lets them be set.
  Their lists and popups stay native.
- **ProgressBar, PageControl** (as Bootstrap's tabs), **ToolBar** (as a
  navbar): drawn.

The places and sizes stay what the form says: the style changes the
look, not the layout. `AutoSize` measures with the style's padding, the
same on both sides, as it measures now.

### New components

What Bootstrap has and the LCL does not, as ordinary controls with an
import of nothing: `Alert` (a panel in a variant, with a close button
that sends `Close`), `Badge` (a small label in a variant), `Card` (a
panel with a header and a footer), and button groups as a `Panel` whose
buttons join.

### In the IDE

The palette shows the new components, the inspector `Style`, `Variant`,
`Outline` and `Size`, and the surface draws a Bootstrap form as it
looks. The IDE's own windows stay native: a Lazarus user expects that.

## Gates

**The oracle is Bootstrap itself.** A test page with Bootstrap 5.3's CSS
and its own markup (`<button class="btn btn-primary">` and so on, each
variant and state) is drawn in Chromium, and its computed colours,
radius, padding and border are read.

1. The page's controls are held to those values, state by state: hover
   and focus made with Playwright, disabled set by the program.
2. The desktop's are held to the same, by the colours of pixels at known
   points of each control in a picture of the window (fill, border,
   text, focus ring), within a stated tolerance for antialiasing. On
   Linux, under Wine, and on Windows and a Mac by hand.
3. The keyboard of the drawn controls: Tab, Space, Enter, Default and
   Cancel act as they do on a native form, with the same printed lines,
   as the gates of every control do now.
4. Sabotages: a variant's colour changed, the focus ring left out, a
   drawn button that does not answer Space.

## Steps

1. The properties in `Catalog`; the page's style sheet; gate 1.
   *Begun 2026-12-26*: `Style` on the form, `Variant` and `Outline` on a
   button (read back on both sides), and `Card` (Kind 52), Bootstrap's
   card: rounded corners, a border, its Caption a header 32 pixels high.
   A page of a Bootstrap form takes 5.3's values from `gui.css` (the body,
   fields with the focus ring, buttons in every variant, cards); the
   desktop draws the card itself (`TCard`) and paints a Bootstrap
   window's body (GTK 3 draws no colour given to a form); its buttons are
   still the system's (step 2). `test/boot.sh` (in stage3): Boot prints
   the same lines on Linux, in Chromium and on Windows, and in pictures
   of the desktop and the page the cards' corners show the body (round),
   their edges the border, the header its ground and line, the window
   Bootstrap's body, and the page's primary button 5.3's primary; square
   corners on either side turn it red. Curve's form is a Bootstrap form,
   its three summary tiles cards. *Gate 1 made*: `test/bootcss.mjs` draws
   Bootstrap 5.3.8's own page (npm's package, pinned by SHA-256 in
   `tools/bootstrap.pin`) beside Boot's in Chromium, light and dark, and
   compares 442 computed values: the body, the card, a field at rest and
   focused, every button variant filled and outlined at rest, under the
   mouse and pressed, a disabled one, the tabs and the progress bar.
   Sabotages: a variant's colour off by one, the focus ring left out, the
   dark link colour left out, each red. *Size done*: Normal, Small,
   Large on buttons and fields, the text at .875 and 1.25 and the radius
   4 and 8, as -sm and -lg; gate 1 holds them (626 values now).
2. *Done 2026-12-26*: a Bootstrap window's buttons are drawn
   (`TBootButton`): its variant's colours in each state, the ring when it
   has the keyboard, Space and Enter, Default and Cancel as the form's.
   Boot presses them by Enter, Escape, the mouse, and Tab then Space, the
   same lines on Linux, in Chromium and on Windows; a button that does not
   answer Space turns it red. (On GTK 3 the keyboard's Tab does not reach
   into a custom control, so the card is a panel that paints itself; and
   GTK tells no leave towards a panel, so a drawn button looks where the
   mouse is while it is under it.)
2. Buttons drawn on the desktop; gates 2 and 3 for them.
3. Fields, check boxes and radio buttons.
4. Alert, Badge, Card, and the tabs, the navbar and the progress bar.
   *Card, the tabs and the progress bar done 2026-12-26*: in a page by
   the style sheet, at the page control's own height; on the desktop a
   strip draws Bootstrap's tabs over the system's row of tabs, at its
   size, so nothing in the pages moves (Curve's steps and lines are the
   same), and a click on it shows the page and sends Change; the progress
   bar is drawn. *Alert, Badge and the navbar done*: an Alert in a
   variant, Dismissible with a close button that hides it and sends
   OnClose; a Badge; a ToolBar of a Bootstrap window is the navbar (its
   ground, its buttons as nav links). GTK's frame around the pages of a
   page control is taken away by the Studio's GTK style sheet; Windows
   keeps its own.
3. *Done 2026-12-26* for the desktop: a field's border is Bootstrap's (on
   GTK 3 by the Studio's GTK style sheet, as GTK keeps an entry's border;
   elsewhere the field has none and its container draws it); check boxes
   and radio buttons are drawn; the focus ring of a button, a field or a
   check is painted outside it by its container (window, card, panel),
   as a browser paints box-shadow. Boot's pictures hold them, light and
   dark (GTK_THEME=Adwaita:dark), on Linux and in Chromium; Windows prints
   the same lines.
5. The palette and the inspector in the IDE.

*Done when* a form with every control in every variant, light and dark,
holds gates 1 to 3 on Linux, in Chromium and under Wine.

## Honest limits

- **Screen readers** know the system's controls. A drawn button is one
  only when the Studio tells them so, through the LCL's accessibility
  objects; that is part of step 2, and has to be tried with Orca and
  NVDA.
- **The system's popups** (a combo box's list, a date picker, menus)
  keep the system's look.
- **Bootstrap moves on.** The values are those of 5.3, written down in
  one file; a later version is a change to that file and its gate.

## Order

After the data controls. Before the charts (`docs/final-plan.md`), so
that a chart in a Bootstrap form takes its colours from the same file.

## Decisions

1. **Our own style with Bootstrap's values**, and Bootstrap's CSS only
   as the oracle of the tests. *Recommended: yes.*
2. **Drawn controls on the desktop** for a Bootstrap form, the system's
   for a native one. *Recommended: yes.* The other way is the look in a
   page only, and the system's look on the desktop.
3. **A form chooses**, and `Native` stays the default. *Recommended:
   yes.*
