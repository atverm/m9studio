// gui.js is the page's half of Gui: the controls are HTML elements, and
// their events are handed to the M9 program, which is WebAssembly.
//
//   import { start } from './gui.js'
//   start ('guimean.wasm', document.getElementById ('app'))

// Gui.Kind, Gui.Prop and Gui.Event, in their order: test/names.sh holds the
// four lists to each other.
export const Kinds = ('Window Label Edit Button Panel Memo CheckBox RadioButton RadioGroup ' +
  'ComboBox ListBox SpinEdit DateEdit ProgressBar TrackBar Image GroupBox ' +
  'ScrollBox PageControl TabSheet Splitter StringGrid TreeView PaintBox ' +
  'MainMenu PopupMenu MenuItem ActionList Action Timer OpenDialog SaveDialog Chart ' +
  'SelectDirectoryDialog CodeEdit ToolBar ToolButton StatusBar Process Surface ' +
  'Connection Query DBGrid DBEdit DBMemo DBCheckBox DBText DBNavigator ' +
  'MapChart PlotChart DBComboBox Card Alert Badge ColorButton').split (' ')   // Connection to DBNavigator are Gui's alone: it makes them as others
const Props = ('Text Color FontColor FontHeight FontStyle Enabled Visible Hint PopupMenu ' +
  'Alignment VerticalAlign WordWrap AutoSize ReadOnly MaxLength TextHint EchoMode ' +
  'Default Cancel Action BevelOuter Checked Items ItemIndex Columns ComboStyle ' +
  'MinValue MaxValue Value Increment Picture Stretch Proportional Center ActivePage ' +
  'ColCount RowCount FixedCols FixedRows DefaultColWidth Titles Editing Row Col ' +
  'ShortCut Interval Title Filter DefaultExt ChartStyle BottomTitle LeftTitle ' +
  'ModalResult Modified SelText Executable Parameters CurrentDirectory Environment ExitCode ' +
  'Projection West East South North Graticule Backdrop Detail Borders Lakes Zoom ' +
  'Style Variant Outline Dismissible Size Tip Scheme UserEdit ' +
  'Parent WindowLeft WindowTop WindowWidth WindowHeight ScreenCount ScreenLeft ScreenTop ScreenWidth ScreenHeight InitialDir').split (' ')   // UserEdit is Gui's alone, of a MapChart; a page has one window and no screens to place it on
const Events = ('Click DblClick Change EditingDone Selection Enter Exit MouseDown MouseMove ' +
  'MouseUp Paint Timer Accept Resize Closed Show Return CloseQuery KeyDown Output Ended Scroll Posted Failed Answer Wheel Hover').split (' ')   // Scroll to Answer are Data's
// Gui's own
Props[100] = 'Cell' ; Props[101] = 'Width' ; Props[102] = 'Content' ; Props[103] = 'Run'
Props[104] = 'WantW' ; Props[105] = 'WantH' ; Props[106] = 'Moved'
Props[107] = 'MouseX' ; Props[108] = 'MouseY' ; Props[109] = 'MouseButton'
Props[110] = 'Colors' ; Props[111] = 'Marks' ; Props[115] = 'Focus' ; Props[116] = 'Remove'
Props[117] = 'Key' ; Props[118] = 'Command' ; Props[119] = 'Select'
Props[120] = 'Grip' ; Props[121] = 'InsideX' ; Props[122] = 'InsideY' ; Props[123] = 'Tab' ; Props[124] = 'Clip' ; Props[125] = 'Fetch' ; Props[126] = 'Answer' ; Props[127] = 'Dark' ; Props[128] = 'Get'
const Inks = ['', 'kw', 'num', 'str', 'com', 'err', 'mdh', 'mds', 'mde', 'mdc', 'mdq', 'mdl']   // Gui.Ink, as cell.js calls them; then Markdown's
const Resized = 100, Moved = 101
const NoValue = -2147483648
const Ev = Object.fromEntries (Events.map ((name, k) => [name, k]))
const ENOSYS = 52, EBADF = 8                   // WASI's errno

class Parked extends Error {}                  // thrown by park, caught by start
class Exit extends Error { constructor (code) { super ('exit ' + code) ; this.code = code } }

const Fields = ['Edit', 'Memo', 'ComboBox', 'SpinEdit', 'DateEdit']
const make = (tag, name, text) => {
  const el = document.createElement (tag)
  if (name) el.className = name
  if (text !== undefined) el.textContent = text
  return el
}
let serial = 0                                 // for ids and radio groups

// A control: an element, and what it takes to set its properties.  `prop'
// has [set, get] for those its kind has; what every control has is Common.
// The designer's surface is made of the same ones (studio/studio.js), so
// it shows what a page will.
//
//   el       the element, which gets the control's place
//   inside   where its children go, when it holds any
//   focus    the element that has the keyboard
export function control (kindName) {
  const c = { kind: kindName, el: null, inside: null, focus: null, prop: {}, on: () => {} }
  const say = (event) => c.on (event)
  const text = (el) => [(s) => { el.textContent = s }, () => el.textContent]
  const flag = (el, name) => [(v) => { el[name] = v !== 0 }, () => el[name] ? 1 : 0]
  const name = 'm9-' + kindName.toLowerCase ()
  const sides = ['left', 'center', 'right']

  switch (kindName) {
  case 'Label': {
    c.el = make ('div', name)
    const inner = make ('span') ; c.el.append (inner)
    c.prop.Text = text (inner)
    c.prop.Alignment = [(v) => { c.el.style.textAlign = sides[v] }]
    c.prop.VerticalAlign = [(v) => { c.el.style.alignItems = ['start', 'center', 'end'][v] }]
    c.prop.WordWrap = [(v) => { c.el.style.whiteSpace = v ? 'pre-wrap' : 'pre' }]
    c.want = (wrap) => wants (c.el, wrap)
    break
  }
  case 'Edit':
    c.el = c.focus = make ('input', name) ; c.el.type = 'text'
    c.prop.Text = [(s) => { c.el.value = s }, () => c.el.value]
    c.prop.MaxLength = [(v) => { if (v > 0) c.el.maxLength = v ; else c.el.removeAttribute ('maxlength') }]
    c.prop.TextHint = [(s) => { c.el.placeholder = s }]
    c.prop.EchoMode = [(v) => { c.el.type = v === 1 ? 'password' : 'text' }]
    c.prop.Alignment = [(v) => { c.el.style.textAlign = sides[v] }]
    break
  case 'Memo':
    c.el = c.focus = make ('textarea', name)
    c.prop.Text = [(s) => { c.el.value = s }, () => c.el.value]
    c.prop.MaxLength = [(v) => { if (v > 0) c.el.maxLength = v ; else c.el.removeAttribute ('maxlength') }]
    c.prop.WordWrap = [(v) => { c.el.wrap = v ? 'soft' : 'off' }]
    break
  case 'Button':
    c.el = c.focus = make ('button', name) ; c.el.type = 'button'
    c.prop.Text = text (c.el)
    c.prop.Default = [(v) => { c.isDefault = v !== 0 ; c.el.classList.toggle ('m9-default', v !== 0) }]
    c.prop.Cancel = [(v) => { c.isCancel = v !== 0 }]
    // Bootstrap's variants, which a form of Style = Bootstrap shows (gui.css)
    const variants = ['', 'primary', 'secondary', 'success', 'danger', 'warning', 'info', 'light', 'dark', 'link']
    c.prop.Variant = [(v) => { c.el.dataset.variant = variants[v] ?? '' }, () => Math.max (variants.indexOf (c.el.dataset.variant ?? ''), 0)]
    c.prop.Outline = [(v) => { c.el.classList.toggle ('m9-outline', v !== 0) }, () => +c.el.classList.contains ('m9-outline')]
    c.el.addEventListener ('click', () => say ('Click'))
    break
  case 'ColorButton':                          // a colour to choose: the browser's own picker
    c.el = c.focus = make ('input', name) ; c.el.type = 'color' ; c.el.value = '#000000'
    c.prop.Text = [(s) => { if (/^#[0-9a-f]{6}$/i.test (s)) c.el.value = s.toLowerCase () }, () => c.el.value]
    c.el.addEventListener ('change', () => say ('Change'))
    break
  case 'Alert': case 'Badge': {                 // Bootstrap's alert and badge, in a variant (none: secondary)
    const shades = ['secondary', 'primary', 'secondary', 'success', 'danger', 'warning', 'info', 'light', 'dark']
    c.el = make ('div', name) ; c.el.dataset.variant = 'secondary'
    const words = make ('span') ; c.el.append (words)
    c.prop.Text = text (words)
    c.variant = 0
    c.prop.Variant = [(v) => { c.variant = v ; c.el.dataset.variant = shades[v] ?? 'secondary' }, () => c.variant]
    if (kindName === 'Alert') {
      const x = make ('button', 'm9-alert-close') ; x.type = 'button' ; x.setAttribute ('aria-label', 'Close') ; x.hidden = true
      c.el.setAttribute ('role', 'alert') ; c.el.append (x)
      x.addEventListener ('click', () => say ('Closed'))
      c.prop.Dismissible = [(v) => { x.hidden = v === 0 }, () => +!x.hidden]
    }
    break
  }
  case 'Card': {                                // Bootstrap's card: a header ('' none) over what stands in it
    c.el = c.inside = make ('div', name)
    const head = make ('div', 'm9-card-header') ; c.el.append (head)
    c.prop.Text = [(s) => { head.textContent = s ; head.hidden = s === '' }, () => head.textContent]
    head.hidden = true
    break
  }
  case 'Panel': {
    c.el = c.inside = make ('div', name)
    const label = make ('span', 'm9-panel-text') ; c.el.append (label)
    c.prop.Text = text (label)
    c.prop.Alignment = [(v) => { label.style.textAlign = ['center', 'left', 'right'][v] }]
    c.prop.BevelOuter = [(v) => { c.el.dataset.bevel = ['none', 'lowered', 'raised'][v] }]
    break
  }
  case 'CheckBox': case 'RadioButton': {
    c.el = make ('label', name)
    const box = c.focus = make ('input') ; box.type = kindName === 'CheckBox' ? 'checkbox' : 'radio'
    const caption = make ('span')
    c.el.append (box, caption)
    c.prop.Text = text (caption)
    c.prop.Checked = [(v) => {
      const was = box.checked
      box.checked = v !== 0
      if (box.checked && !was && c.others) c.others ()
    }, () => box.checked ? 1 : 0]
    box.addEventListener ('change', () => {
      if (c.others) c.others ()
      say ('Change') ; say ('Click')
    })
    c.radio = kindName === 'RadioButton' ? box : null
    break
  }
  case 'RadioGroup': {
    c.el = make ('fieldset', name)
    const legend = make ('legend'), rows = make ('div', 'm9-rows') ; c.el.append (legend, rows)
    const group = 'm9g' + ++serial, boxes = () => [...rows.querySelectorAll ('input')]
    c.focus = rows
    c.prop.Text = text (legend)
    c.prop.Items = lines ((all) => {
      const was = boxes ().findIndex ((b) => b.checked)      // it stays, as in the LCL
      rows.replaceChildren (...all.map ((s) => {
        const l = make ('label') , r = make ('input') ; r.type = 'radio' ; r.name = group
        r.addEventListener ('change', () => say ('Click'))
        l.append (r, make ('span', '', s))
        return l
      }))
      if (boxes ()[was]) boxes ()[was].checked = true
    })
    c.prop.ItemIndex = [(v) => { boxes ().forEach ((b, k) => { b.checked = k === v }) }, () => boxes ().findIndex ((b) => b.checked)]
    c.prop.Columns = [(v) => { rows.style.columnCount = Math.max (v, 1) }]
    break
  }
  case 'ComboBox': {
    // a field with a list, or a list alone: what the user types may be
    // anything in the first
    c.el = make ('div', name)
    const field = make ('input') ; field.type = 'text'
    const pick = make ('select') ; pick.tabIndex = -1
    c.el.append (field, pick)
    c.focus = field
    let all = [], only = false
    const fill = () => { pick.replaceChildren (...all.map ((s) => make ('option', '', s))) ; pick.selectedIndex = all.indexOf (field.value) }
    c.prop.Items = lines ((got) => { all = got ; fill () })
    c.prop.Text = [(s) => { if (only && !all.includes (s)) return ; field.value = s ; pick.selectedIndex = all.indexOf (s) }, () => field.value]
    c.prop.ItemIndex = [(v) => { const k = Math.min (v, all.length - 1) ; pick.selectedIndex = k ; field.value = k < 0 ? '' : all[k] },
      () => all.indexOf (field.value)]
    c.prop.ComboStyle = [(v) => {
      only = v === 1
      c.el.classList.toggle ('m9-listonly', only)
      field.hidden = only ; pick.tabIndex = only ? 0 : -1 ; c.focus = only ? pick : field
      if (only && !all.includes (field.value)) field.value = ''
    }]
    pick.addEventListener ('change', () => { field.value = pick.value ; say ('Change') ; say ('Selection') })
    field.addEventListener ('input', () => { pick.selectedIndex = all.indexOf (field.value) })
    pick.setAttribute ('aria-label', 'the choices')
    c.focuses = [field, pick]
    break
  }
  case 'ListBox': {
    c.el = c.focus = make ('select', name) ; c.el.size = 2
    c.prop.Items = lines ((all) => { c.el.replaceChildren (...all.map ((s) => make ('option', '', s))) ; c.el.selectedIndex = -1 })
    c.prop.ItemIndex = [(v) => { c.el.selectedIndex = Math.min (v, c.el.length - 1) }, () => c.el.selectedIndex]
    c.el.addEventListener ('change', () => say ('Selection'))
    c.el.addEventListener ('click', () => say ('Click'))
    c.el.addEventListener ('dblclick', () => say ('DblClick'))
    break
  }
  case 'SpinEdit': {
    c.el = c.focus = make ('input', name) ; c.el.type = 'number' ; c.el.min = 0 ; c.el.max = 100 ; c.el.value = 0
    const held = (v) => {
      const lo = +c.el.min, hi = +c.el.max                   // the same, and there is no limit, as in the LCL
      return hi > lo ? Math.min (Math.max (v, lo), hi) : v
    }
    const now = () => held (Math.trunc (+c.el.value) || 0)
    const limit = (which) => [(v) => { c.el[which] = v ; c.el.value = now () }, () => +c.el[which]]
    c.prop.MinValue = limit ('min')
    c.prop.MaxValue = limit ('max')
    c.prop.Value = [(v) => { c.el.value = held (v) }, now]
    c.prop.Increment = [(v) => { c.el.step = v }]
    c.el.addEventListener ('change', () => { c.el.value = now () })
    break
  }
  case 'DateEdit':
    c.el = c.focus = make ('input', name) ; c.el.type = 'date'
    c.prop.Text = [(s) => { c.el.value = s }, () => c.el.value]
    break
  case 'ProgressBar': case 'TrackBar': {
    const track = kindName === 'TrackBar'
    let lo = 0, hi = track ? 10 : 100, at = 0
    c.el = make ('input', name) ; c.el.type = 'range'
    if (!track) { c.el = make ('div', name) ; c.el.setAttribute ('role', 'progressbar') ; c.el.append (make ('div')) }
    else { c.focus = c.el ; c.el.addEventListener ('input', () => { at = +c.el.value ; say ('Change') }) }
    const show = () => {
      at = Math.min (Math.max (at, lo), hi)
      if (track) { c.el.min = lo ; c.el.max = hi ; c.el.value = at ; return }
      c.el.firstChild.style.width = (hi > lo ? 100 * (at - lo) / (hi - lo) : 0) + '%'
      c.el.setAttribute ('aria-valuemin', lo) ; c.el.setAttribute ('aria-valuemax', hi) ; c.el.setAttribute ('aria-valuenow', at)
    }
    c.prop.MinValue = [(v) => { lo = v ; show () }, () => lo]
    c.prop.MaxValue = [(v) => { hi = v ; show () }, () => hi]
    c.prop.Value = [(v) => { at = v ; show () }, () => at]
    show ()
    break
  }
  case 'Image': {
    c.el = make ('div', name)
    const img = make ('img') ; img.alt = ''
    let stretch = false, keep = false, center = false
    const fit = () => {
      img.style.width = img.style.height = stretch ? '100%' : ''
      img.style.objectFit = keep ? 'contain' : 'fill'
      img.style.objectPosition = center ? 'center' : 'left top'
      c.el.style.display = center && !stretch ? 'grid' : 'block'
      c.el.style.placeContent = 'center'
    }
    c.prop.Picture = [(s) => { if (s === '') img.remove () ; else { img.src = s ; c.el.append (img) } }]
    c.prop.Stretch = [(v) => { stretch = v !== 0 ; fit () }]
    c.prop.Proportional = [(v) => { keep = v !== 0 ; fit () }]
    c.prop.Center = [(v) => { center = v !== 0 ; fit () }]
    fit ()
    break
  }
  case 'GroupBox': {
    c.el = make ('div', name) ; c.el.setAttribute ('role', 'group')
    const caption = make ('span', 'm9-caption') ; caption.id = 'm9c' + ++serial
    c.el.setAttribute ('aria-labelledby', caption.id)
    c.inside = make ('div', 'm9-inside') ; c.el.append (caption, c.inside)
    c.prop.Text = text (caption)
    break
  }
  case 'ScrollBox':
    c.el = c.inside = make ('div', name)
    break
  case 'PageControl': {
    c.el = make ('div', name)
    const tabs = make ('div', 'm9-tabs') ; tabs.setAttribute ('role', 'tablist')
    c.inside = make ('div', 'm9-inside')
    c.el.append (tabs, c.inside)
    c.pages = []
    c.active = null
    c.show = (page) => {
      c.active = page
      for (const p of c.pages) {
        p.el.hidden = p !== page
        p.tab.setAttribute ('aria-selected', p === page) ; p.tab.tabIndex = p === page ? 0 : -1
      }
    }
    c.take = (page) => {
      tabs.append (page.tab) ; c.pages.push (page) ; c.show (c.active || page)
      page.tab.addEventListener ('click', () => { if (c.active === page) return ; c.show (page) ; say ('Change') })
    }
    tabs.addEventListener ('keydown', (e) => {
      const step = { ArrowRight: 1, ArrowLeft: -1 }[e.key]
      if (!step) return
      const next = c.pages[(c.pages.indexOf (c.active) + step + c.pages.length) % c.pages.length]
      next.tab.focus () ; next.tab.click ()
    })
    break
  }
  case 'TabSheet':
    c.el = c.inside = make ('div', name) ; c.el.setAttribute ('role', 'tabpanel')
    c.tab = make ('button', 'm9-tab') ; c.tab.type = 'button' ; c.tab.setAttribute ('role', 'tab')
    c.prop.Text = text (c.tab)
    break
  case 'Splitter': {
    c.el = make ('div', name)
    let across = true, grab = 0
    c.moved = 0
    c.prop.Moved = [(v) => { across = v !== 0 ; c.el.style.cursor = across ? 'col-resize' : 'row-resize' }]
    const where = (e) => across ? e.offsetX : e.offsetY
    c.el.addEventListener ('pointerdown', (e) => { grab = where (e) ; c.el.setPointerCapture (e.pointerId) })
    c.el.addEventListener ('pointermove', (e) => {
      if (!c.el.hasPointerCapture (e.pointerId) || where (e) === grab) return
      c.moved = Math.round (where (e) - grab) ; say ('Moved')
    })
    break
  }
  case 'StringGrid': grid (c, name, say) ; break
  case 'CodeEdit': code (c, name, say) ; break
  case 'ToolBar':
    c.el = c.inside = make ('div', name) ; c.el.setAttribute ('role', 'toolbar')
    break
  case 'ToolButton':
    c.el = make ('button', name) ; c.el.type = 'button' ; c.el.tabIndex = -1       // the Tab key goes past, as on the desktop
    c.prop.Text = [(s) => { c.el.classList.toggle ('m9-gap', s === '-') ; c.el.textContent = s === '-' ? '' : s ; c.line = s === '-' },
      () => c.line ? '-' : c.el.textContent]
    c.prop.Checked = [(v) => { c.el.setAttribute ('aria-pressed', v !== 0) }, () => c.el.getAttribute ('aria-pressed') === 'true' ? 1 : 0]
    c.el.addEventListener ('mousedown', (e) => e.preventDefault ())                  // the field keeps the keyboard
    c.el.addEventListener ('click', () => { if (!c.line) say ('Click') })
    break
  case 'StatusBar':
    c.el = make ('div', name) ; c.el.setAttribute ('role', 'status')
    c.prop.Text = text (c.el)
    break
  case 'TreeView': tree (c, name, say) ; break
  case 'Surface':
    // a form that is being designed, and a glass over it that has the mouse
    // and the keyboard
    c.el = make ('div', name)
    c.inside = make ('div', 'm9-sheet') ; c.inside.inert = true
    c.focus = make ('div', 'm9-glass') ; c.focus.tabIndex = 0
    c.focus.setAttribute ('role', 'application') ; c.focus.setAttribute ('aria-label', 'the form')
    c.el.append (c.inside, c.focus)
    // for what is chosen, and not for the window's buttons
    c.el.addEventListener ('keydown', (e) => { if (/^(Arrow|Enter$|Escape$)/.test (e.key)) { e.preventDefault () ; e.stopPropagation () } })
    break
  case 'PaintBox': case 'Chart': case 'MapChart': case 'PlotChart':
    c.el = make ('canvas', name)
    if (kindName !== 'PaintBox') c.el.setAttribute ('role', 'img')
    break
  default:                                     // it is not to be seen
    c.prop.Text = [(s) => { c.text = s ; c.changed?.() }, () => c.text || '']
  }

  if (c.el) {
    const field = Fields.includes (kindName)
    const all = c.focuses || [c.focus]
    if (field) {
      const input = kindName === 'ComboBox' ? c.el.firstChild : c.el
      input.addEventListener ('input', () => say ('Change'))
      input.addEventListener ('change', () => say ('EditingDone'))
      if (kindName !== 'ComboBox') c.prop.ReadOnly = [(v) => { c.el.readOnly = v !== 0 }]
    }
    if (c.focus) {
      c.el.addEventListener ('keydown', (e) => { if (!Alone.includes (e.key)) say ('KeyDown') })
      c.el.addEventListener ('focusin', (e) => { if (!c.el.contains (e.relatedTarget)) say ('Enter') })
      c.el.addEventListener ('focusout', (e) => { if (!c.el.contains (e.relatedTarget)) say ('Exit') })
    }
    c.prop.Enabled = [(v) => {
      c.off = v === 0
      c.el.classList.toggle ('m9-off', c.off)
      if (c.el.tagName !== 'DIV') c.el.disabled = c.off
      for (const el of all) if (el && el !== c.el) el.disabled = c.off
      c.el.inert = c.off                       // and what stands in it
    }, () => c.off ? 0 : 1]
    c.prop.Visible = [(v) => { c.unseen = v === 0 ; c.el.style.display = c.unseen ? 'none' : c.display || '' }, () => c.unseen ? 0 : 1]
    c.prop.Hint = [(s) => { c.el.title = s }, () => c.el.title]
    if (kindName === 'Button' || field) {      // Bootstrap's -sm and -lg (gui.css)
      c.size = 0
      c.prop.Size = [(v) => { c.size = v ; c.el.dataset.size = ['', 'small', 'large'][v] ?? '' }, () => c.size]
    }
    c.prop.Color = [(s) => { c.el.style.background = s }]
    c.prop.FontColor = [(s) => { c.el.style.color = s }]
    c.prop.FontHeight = [(v) => { c.el.style.fontSize = v ? Math.abs (v) + 'px' : '' }]
    c.prop.FontStyle = [(v) => {
      c.el.style.fontWeight = v & 1 ? 'bold' : '' ; c.el.style.fontStyle = v & 2 ? 'italic' : ''
      c.el.style.textDecoration = [v & 4 ? 'underline' : '', v & 8 ? 'line-through' : ''].join (' ').trim ()
    }]
    if (['Label', 'Button', 'CheckBox', 'RadioButton'].includes (kindName)) c.prop.AutoSize = [() => {}]
    if (!c.want) c.want = () => wants (c.el, 0)
  }
  return c
}

// the size that shows all of an element, no wider than wrap when that is
// not 0
function wants (el, wrap) {
  const copy = el.cloneNode (true)
  copy.removeAttribute ('data-control')
  Object.assign (copy.style, { position: 'absolute', visibility: 'hidden', height: 'max-content', width: wrap ? wrap + 'px' : 'max-content', display: '' })
  copy.classList.add ('m9-measured')
  const at = el.isConnected && el.parentNode ? el.parentNode : document.body
  at.append (copy)
  const r = copy.getBoundingClientRect ()
  copy.remove ()
  return [Math.ceil (r.width), Math.ceil (r.height)]
}

// Items: put (lines) shows them
function lines (put) {
  let now = ''
  return [(s) => { now = s ; put (s === '' ? [] : s.split ('\n')) }, () => now]
}

// a StringGrid: a table in a box that scrolls
function grid (c, name, say) {
  c.el = c.focus = make ('div', name) ; c.el.tabIndex = 0 ; c.el.setAttribute ('role', 'grid')
  const table = make ('table') ; c.el.append (table)
  let cols = 5, rows = 5, fixedCols = 1, fixedRows = 1, width = 64, editing = false, col = 1, row = 1
  const cells = new Map (), widths = new Map ()
  const key = (i, j) => i + ',' + j
  const build = () => {
    const group = make ('colgroup')
    let total = 0
    for (let i = 0 ; i < cols ; i++) {
      const w = widths.get (i) ?? width, e = make ('col') ; e.style.width = w + 'px' ; total += w ; group.append (e)
    }
    table.style.width = total + 'px'
    const body = make ('tbody')
    for (let j = 0 ; j < rows ; j++) {
      const tr = make ('tr')
      for (let i = 0 ; i < cols ; i++) {
        const fixed = i < fixedCols || j < fixedRows
        const td = make (fixed ? 'th' : 'td', '', cells.get (key (i, j)) || '')
        td.dataset.at = key (i, j)
        if (!fixed) td.setAttribute ('role', 'gridcell')
        tr.append (td)
      }
      body.append (tr)
    }
    table.replaceChildren (group, body)
    col = Math.min (Math.max (col, fixedCols), Math.max (cols - 1, 0)) ; row = Math.min (Math.max (row, fixedRows), Math.max (rows - 1, 0))
    mark ()
  }
  const at = (i, j) => table.rows[j]?.cells[i]
  const mark = () => {
    table.querySelector ('[aria-selected]')?.removeAttribute ('aria-selected')
    at (col, row)?.setAttribute ('aria-selected', 'true')
  }
  // building is put off: a program sets many properties, then many cells
  let due = false
  const later = () => { if (due) return ; due = true ; queueMicrotask (() => { due = false ; build () }) }
  const number = (get, set) => [(v) => { set (Math.max (v, 0)) ; later () }, get]
  c.prop.ColCount = number (() => cols, (v) => { cols = v })
  c.prop.RowCount = number (() => rows, (v) => { rows = v })
  c.prop.FixedCols = number (() => fixedCols, (v) => { fixedCols = v })
  c.prop.FixedRows = number (() => fixedRows, (v) => { fixedRows = v })
  c.prop.DefaultColWidth = number (() => width, (v) => { width = v })
  c.prop.Width = [(v, i) => { widths.set (i, v) ; later () }]
  c.prop.Editing = [(v) => { editing = v !== 0 }]
  c.prop.Titles = [(s) => {
    if (fixedRows > 0) s.split ('\n').forEach ((t, k) => { if (fixedCols + k < cols) cells.set (key (fixedCols + k, 0), t) })
    later ()
  }]
  c.prop.Cell = [(s, i, j) => { cells.set (key (i, j), s) ; if (!due) { const td = at (i, j) ; if (td) td.textContent = s } },
    (i, j) => cells.get (key (i, j)) || '']
  c.prop.Row = [(v) => { row = v ; if (!due) mark () }, () => row]
  c.prop.Col = [(v) => { col = v ; if (!due) mark () }, () => col]
  const go = (i, j) => {
    if (i < fixedCols || j < fixedRows || i >= cols || j >= rows || (i === col && j === row)) return
    col = i ; row = j ; mark () ; at (i, j).scrollIntoView ({ block: 'nearest', inline: 'nearest' }) ; say ('Selection')
  }
  const edit = (first) => {
    const td = at (col, row) ; if (!editing || !td || td.querySelector ('input')) return
    const i = col, j = row, field = make ('input') ; field.value = first ?? td.textContent
    td.replaceChildren (field) ; field.focus ()
    let done = false
    const end = (keep) => {
      if (done) return
      done = true
      const changed = field.value !== (cells.get (key (i, j)) || '')     // a cell is done when it was changed, as on the desktop
      if (keep) cells.set (key (i, j), field.value)
      td.textContent = cells.get (key (i, j)) || ''
      if (keep && changed) say ('EditingDone')
    }
    field.addEventListener ('blur', () => end (true))
    field.addEventListener ('keydown', (e) => {
      e.stopPropagation ()
      if (e.key === 'Enter' || e.key === 'Escape') { end (e.key === 'Enter') ; c.el.focus () }
    })
  }
  c.el.addEventListener ('mousedown', (e) => {
    const td = e.target.closest ('td') ; if (!td) return
    const [i, j] = td.dataset.at.split (',').map (Number)
    if (i === col && j === row && document.activeElement === c.el) edit () ; else go (i, j)
  })
  c.el.addEventListener ('dblclick', () => { say ('DblClick') ; edit () })
  c.el.addEventListener ('keydown', (e) => {
    const [i, j] = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[e.key] || [0, 0]
    if (i || j) { e.preventDefault () ; go (col + i, row + j) }
    else if (e.key === 'F2') edit ()
    else if (editing && e.key.length === 1 && !e.ctrlKey && !e.metaKey && !e.altKey) { e.preventDefault () ; edit (e.key) }
  })
  build ()
}

// a TreeView: a row for each line, under the line that is less indented
function tree (c, name, say) {
  c.el = c.focus = make ('div', name) ; c.el.tabIndex = 0 ; c.el.setAttribute ('role', 'tree')
  let rows = [], chosen = -1
  const parentOf = (k) => { for (let i = k - 1 ; i >= 0 ; i--) if (rows[i].level < rows[k].level) return i ; return -1 }
  const show = () => rows.forEach ((r, k) => {
    let p = parentOf (k), seen = true
    while (p >= 0) { if (!rows[p].open) seen = false ; p = parentOf (p) }
    r.el.hidden = !seen
    if (r.many) r.el.setAttribute ('aria-expanded', r.open)
    if (k === chosen) r.el.setAttribute ('aria-selected', 'true') ; else r.el.removeAttribute ('aria-selected')
  })
  const pick = (k) => { if (k === chosen) return ; chosen = k ; show () ; rows[k].el.scrollIntoView ({ block: 'nearest' }) ; say ('Selection') }
  const seen = (k, step) => { for (let i = k + step ; i >= 0 && i < rows.length ; i += step) if (!rows[i].el.hidden) return i ; return k }
  c.prop.Items = lines ((all) => {
    rows = all.map ((s) => ({ level: Math.floor ((s.length - s.trimStart ().length) / 2), text: s.trim (), open: false }))
    rows.forEach ((r, k) => {
      r.level = Math.min (r.level, k === 0 ? 0 : rows[k - 1].level + 1)
      if (k > 0) rows[k - 1].many = r.level > rows[k - 1].level
    })
    chosen = -1
    c.el.replaceChildren (...rows.map ((r, k) => {
      r.el = make ('div', 'm9-node') ; r.el.setAttribute ('role', 'treeitem') ; r.el.setAttribute ('aria-level', r.level + 1)
      r.el.style.paddingLeft = 4 + 16 * r.level + 'px'
      const knob = make ('span', 'm9-knob')
      r.el.append (knob, make ('span', '', r.text))
      knob.addEventListener ('mousedown', (e) => { if (r.many) { e.stopPropagation () ; r.open = !r.open ; show () } })
      r.el.addEventListener ('mousedown', () => pick (k))
      r.el.addEventListener ('dblclick', () => { if (r.many) { r.open = !r.open ; show () } })
      return r.el
    }))
    show ()
  })
  c.prop.ItemIndex = [(v) => {
    chosen = v >= 0 && v < rows.length ? v : -1
    for (let p = chosen < 0 ? -1 : parentOf (chosen) ; p >= 0 ; p = parentOf (p)) rows[p].open = true
    show ()
  }, () => chosen]
  c.el.addEventListener ('click', () => say ('Click'))
  c.el.addEventListener ('dblclick', () => say ('DblClick'))
  c.el.addEventListener ('keydown', (e) => {
    const r = rows[chosen]
    if (e.key === 'ArrowDown') pick (seen (chosen, 1)) ; else if (e.key === 'ArrowUp') pick (Math.max (seen (chosen, -1), 0))
    else if (e.key === 'ArrowRight' && r?.many) { r.open = true ; show () }
    else if (e.key === 'ArrowLeft' && r) { if (r.many && r.open) { r.open = false ; show () } else if (parentOf (chosen) >= 0) pick (parentOf (chosen)) }
    else return
    e.preventDefault ()
  })
}

// A CodeEdit is the tutorial's editor, m9c's tools/edit/cell.js, which
// index.html loads.  The program brings the colours and the mistakes.
// Columns count characters, and JavaScript's strings do not.
function code (c, name, say) {
  c.el = make ('div', name)
  const gutter = make ('pre', 'm9-gutter'), stack = make ('div', 'm9-stack'), back = make ('pre'), area = c.focus = make ('textarea')
  gutter.setAttribute ('aria-hidden', 'true') ; back.setAttribute ('aria-hidden', 'true')
  area.spellcheck = false ; area.wrap = 'off' ; area.setAttribute ('autocapitalize', 'off')
  stack.append (back, area) ; c.el.append (gutter, stack)
  const cell = globalThis.M9Cell.attach ({ textarea: area, backdrop: back, gutter, lex: null, check: null, indent: true })
  let kept = '', modified = false, marks = [], where = ''
  const all = () => area.value.split ('\n')
  const wide = (s) => /[\ud800-\udbff]/.test (s)
  const units = (s, col) => wide (s) ? [...s].slice (0, col - 1).join ('').length + 1 : col      // a column as JavaScript counts
  const offset = (row, col) => {
    const l = all (), r = Math.min (Math.max (row, 1), l.length)
    return l.slice (0, r - 1).reduce ((n, s) => n + s.length + 1, 0) + Math.min (units (l[r - 1], Math.max (col, 1)) - 1, l[r - 1].length)
  }
  const cursor = () => {
    const at = area.selectionDirection === 'backward' ? area.selectionStart : area.selectionEnd, before = area.value.slice (0, at)
    return [before.split ('\n').length, [...before.slice (before.lastIndexOf ('\n') + 1)].length + 1]
  }
  const place = () => area.selectionStart + ' ' + area.selectionEnd
  const choose = (a, b) => {
    area.setSelectionRange (a, b) ; where = place ()
    const h = parseFloat (getComputedStyle (area).lineHeight), top = (area.value.slice (0, b).split ('\n').length - 1) * h
    if (top < area.scrollTop || top + 2 * h > area.scrollTop + area.clientHeight) area.scrollTop = Math.max (top - area.clientHeight / 2, 0)
    cell.syncScroll ()
  }
  c.prop.Text = [(s) => { cell.setBuffer (s) ; kept = s ; modified = false ; choose (0, 0) }, () => area.value]
  c.prop.ReadOnly = [(v) => { area.readOnly = v !== 0 }]
  c.prop.Modified = [(v) => { modified = v !== 0 ; kept = area.value }, () => modified || area.value !== kept ? 1 : 0]
  c.prop.Row = [(v) => { const a = offset (v, 1) ; choose (a, a) }, () => cursor ()[0]]
  c.prop.Col = [(v) => { const a = offset (cursor ()[0], v) ; choose (a, a) }, () => cursor ()[1]]
  c.prop.Select = [(s) => { const [r, k, r2, k2] = s.split (' ').map (Number) ; choose (offset (r, k), offset (r2, k2)) }]
  c.prop.SelText = [(s) => { cell.insert (s) ; where = place () }, () => area.value.slice (area.selectionStart, area.selectionEnd)]
  // the desktop's alone (Gui.Prop): taken, and nothing changes here
  let tip = '', scheme = ''
  c.prop.Tip = [(s) => { tip = s }, () => tip]
  c.prop.Scheme = [(s) => { scheme = s }, () => scheme]
  c.prop.Colors = [(s) => {
    const l = all ()
    cell.paint (s.split ('\n').filter (Boolean).map ((x) => {
      const [row, col, len, ink] = x.split (' ').map (Number), t = l[row - 1] ?? ''
      return [row, units (t, col), units (t, col + len), Inks[ink]]
    }))
    cell.syncScroll ()
  }]
  c.prop.Marks = [(s) => {
    const l = all ()
    marks = s.split ('\n').filter (Boolean).map ((x) => {
      const [, row, col, msg] = /^(\d+) (\d+) (.*)$/.exec (x)
      return { line: +row, col: units (l[row - 1] ?? '', +col), msg }
    })
    cell.mark (marks)
  }]
  area.addEventListener ('input', () => say ('Change'))
  document.addEventListener ('selectionchange', () => {
    if (document.activeElement !== area || place () === where) return
    where = place () ; say ('Selection')
  })
  area.addEventListener ('mousemove', (e) => {
    const look = getComputedStyle (area)
    const row = Math.floor ((e.offsetY + area.scrollTop - parseFloat (look.paddingTop)) / parseFloat (look.lineHeight)) + 1
    area.title = marks.find ((m) => m.line === row)?.msg ?? ''
  })
  c.insert = cell.insert
}

const Keys = { Enter: 'Enter', Escape: 'Esc', Delete: 'Del', Insert: 'Ins', Home: 'Home', End: 'End', PageUp: 'PgUp', PageDown: 'PgDn',
  ArrowLeft: 'Left', ArrowRight: 'Right', ArrowUp: 'Up', ArrowDown: 'Down', ' ': 'Space', Tab: 'Tab', Backspace: 'BkSp' }
// a key as Lazarus writes a short cut; the parts of `s' may be in any order
const keyOf = (e) => (e.ctrlKey ? 'Ctrl+' : '') + (e.shiftKey ? 'Shift+' : '') + (e.altKey ? 'Alt+' : '') + (e.metaKey ? 'Meta+' : '') +
  (Keys[e.key] || (/^(Key|Digit)/.test (e.code) ? e.code.slice (-1) : e.key.toUpperCase ()))
const Alone = ['Control', 'Shift', 'Alt', 'Meta', 'CapsLock', 'AltGraph']
const ordered = (s) => { const p = s.split ('+'), k = p.pop () ; return ['Ctrl', 'Shift', 'Alt', 'Meta'].filter ((m) => p.includes (m)).map ((m) => m + '+').join ('') + k }

export async function start (url, root) {
  const items = []                             // control number -> control; 0 is the window
  const utf8 = new TextDecoder (), toUtf8 = new TextEncoder ()
  let wasm = null, stopped = false, said = ''
  const shown = []                             // the windows that are seen, the front one last
  let aside = false                            // the keyboard leaves a field and comes back at once
  let setting = false                          // the program is at work: the change is not the user's
  const mouse = { x: 0, y: 0, button: 0, grip: 0 }, moved = { by: 0 }
  let pressed = ''                             // the key of a KeyDown
  let clip = ''                                // the clipboard, as far as a page knows it
  const answers = new Map ()                   // what the server said to each control that asked
  let going = false, agreed = false            // the page is about to be left; the program lets it
  const asked = new Set ()                     // paint boxes that are to be drawn

  // The memory's buffer is a new one after each growth: never keep a view.
  const view = () => new DataView (wasm.memory.buffer)
  const bytes = (p, n) => new Uint8Array (wasm.memory.buffer, p, n)
  const str = (p, n) => utf8.decode (bytes (p, n))

  const place = (el, x, y, w, h) =>
    Object.assign (el.style, { left: x + 'px', top: y + 'px', width: w + 'px', height: h + 'px' })

  // A program that traps has lost its stack: it gets no more events, and
  // the page says so instead of going quiet.
  function stop (why) {
    stopped = true
    console.error (why)
    const p = document.createElement ('pre')
    p.className = 'm9-stopped' ; p.setAttribute ('role', 'alert')
    for (const w of shown) if (w.id > 0) w.el.close ()      // it would lie over this
    p.textContent = 'The program stopped.\n' + said + (why && why.message ? why.message : why)
    root.append (p)
  }

  // One event at a time: what comes while a handler is at work (a dialog's
  // focus, say) waits for it.
  const queue = []
  let busy = false
  function deliver (control, event) {
    queue.push ([control, event])
    if (busy) return
    busy = true
    while (queue.length > 0 && !stopped) { const e = queue.shift () ; if (e) send (...e) ; else over () }
    busy = false
  }
  function send (control, event) {
    if (stopped) return
    try { if (wasm.m9gui_event (control, event) !== 0) stop ('a handler let an exception escape') }
    catch (e) { stop (e) }
  }

  // an event of control `id' by its name; none while the program sets things
  const tell = (id, name) => {
    if (setting || (items[id].dead && name !== 'Paint')) return
    if (name === 'Moved') { moved.by = items[id].moved ; deliver (id, Moved) } else deliver (id, Ev[name])
  }

  function listen (id, c) {
    c.on = (name) => { if (!aside || (name !== 'Enter' && name !== 'Exit')) tell (id, name) }
    if (c.kind === 'Surface') {
      const glass = c.focus
      const at = (name) => (e) => {
        const r = glass.getBoundingClientRect ()
        mouse.x = Math.round (e.clientX - r.left) ; mouse.y = Math.round (e.clientY - r.top) ; mouse.button = [0, 2, 1][e.button] ?? 0
        mouse.grip = +(e.target.dataset?.grip ?? 0)
        pressed = [e.shiftKey && 'Shift', e.ctrlKey && 'Ctrl', e.altKey && 'Alt', e.metaKey && 'Meta'].filter (Boolean).join ('+')
        if (name === 'MouseDown') { glass.focus ({ preventScroll: true }) ; glass.setPointerCapture (e.pointerId) ; e.preventDefault () }
        tell (id, name)
      }
      for (const [dom, name] of [['pointerdown', 'MouseDown'], ['pointermove', 'MouseMove'], ['pointerup', 'MouseUp'], ['dblclick', 'DblClick']])
        glass.addEventListener (dom, at (name))
      return
    }
    if (!['Label', 'Panel', 'Card', 'Image', 'PaintBox', 'Chart', 'MapChart', 'PlotChart'].includes (c.kind)) return
    const at = (e) => {
      const r = c.el.getBoundingClientRect ()
      mouse.x = Math.round (e.clientX - r.left) ; mouse.y = Math.round (e.clientY - r.top) ; mouse.button = [0, 2, 1][e.button] ?? 0
    }
    // a panel hears of itself and not of what stands in it
    const own = (e) => !e.target.closest ('[data-control]') || e.target.closest ('[data-control]') === c.el
    for (const [dom, name] of [['mousedown', 'MouseDown'], ['mousemove', 'MouseMove'], ['mouseup', 'MouseUp'], ['click', 'Click'], ['dblclick', 'DblClick']])
      c.el.addEventListener (dom, (e) => { if (own (e)) { at (e) ; tell (id, name) } })
    // the wheel over what is drawn: 1 away from the user, -1 towards; the page does not scroll
    if (c.el.tagName === 'CANVAS')
      c.el.addEventListener ('wheel', (e) => { e.preventDefault () ; at (e) ; mouse.button = e.deltaY < 0 ? 1 : -1 ; tell (id, 'Wheel') }, { passive: false })
  }

  // --- menus: the bar is made again whenever an item of it changed
  const childrenOf = (id) => items.map ((c, k) => [c, k]).filter (([c]) => c.parent === id && c.kind === 'MenuItem')
  function entries (id, close) {
    return childrenOf (id).filter (([c]) => !c.unseen).map (([c, k]) => {
      if (c.text === '-') { const line = make ('div', 'm9-rule') ; line.setAttribute ('role', 'separator') ; return line }
      const row = make ('div', 'm9-item') ; row.setAttribute ('role', 'menuitem') ; row.tabIndex = -1
      if (c.off) row.setAttribute ('aria-disabled', 'true')
      const tick = make ('span', 'm9-tick', c.checked ? '\u2713' : '')
      const many = childrenOf (k).length > 0
      row.append (tick, make ('span', '', c.text), make ('span', 'm9-key', many ? '\u25b8' : c.shortCut || ''))
      if (many) { const sub = make ('div', 'm9-menu') ; sub.setAttribute ('role', 'menu') ; sub.append (...entries (k, close)) ; row.append (sub) }
      row.addEventListener ('click', (e) => { e.stopPropagation () ; if (c.off || many) return ; close () ; tell (k, 'Click') })
      return row
    })
  }
  let open = null                              // the menu that is down
  const shut = () => { open?.remove () ; open = null ; document.querySelector ('.m9-down')?.classList.remove ('m9-down') }
  function drop (id, x, y) {
    shut ()
    open = make ('div', 'm9-menu m9-drop') ; open.setAttribute ('role', 'menu')
    open.append (...entries (id, shut))
    open.style.left = x + 'px' ; open.style.top = y + 'px'
    // in its window: what is outside a modal one is behind it, and dead
    const win = windowOf (id)
    if (win.id === 0) { document.body.append (open) ; return }
    Object.assign (open.style, { position: 'fixed', left: x - scrollX + 'px', top: y - scrollY + 'px' })     // or the window would cut it off
    win.el.append (open)
  }
  addEventListener ('mousedown', (e) => { if (open && !open.contains (e.target) && !e.target.closest?.('.m9-top')) shut () })
  function menubar (win) {
    const main = items.findIndex ((c) => c.kind === 'MainMenu' && c.parent === win.id)
    if (main < 0) return
    win.bar.replaceChildren (...childrenOf (main).filter (([c]) => !c.unseen).map (([c, k]) => {
      const b = make ('button', 'm9-top', c.text) ; b.type = 'button' ; b.setAttribute ('role', 'menuitem') ; b.disabled = !!c.off
      b.addEventListener ('click', () => {
        if (childrenOf (k).length === 0) { shut () ; tell (k, 'Click') ; return }
        if (b.classList.contains ('m9-down')) { shut () ; return }
        const r = b.getBoundingClientRect () ; drop (k, r.left + scrollX, r.bottom + scrollY) ; b.classList.add ('m9-down')
      })
      return b
    }))
  }
  let barDue = false
  const rebar = () => { if (barDue) return ; barDue = true ; queueMicrotask (() => { barDue = false ; items.filter ((c) => c.kind === 'Window').forEach (menubar) }) }

  // the window hears of a key first, as on the desktop
  addEventListener ('keydown', (e) => {
    if (open || Alone.includes (e.key) || shown.length === 0) return
    pressed = keyOf (e) ; tell (shown.at (-1).id, 'KeyDown')
  }, true)
  addEventListener ('keydown', (e) => {
    if (open) {
      const all = [...open.querySelectorAll ('.m9-item')].filter ((el) => el.offsetParent)
      const k = all.indexOf (document.activeElement)
      if (e.key === 'Escape') shut ()
      else if (e.key === 'ArrowDown') all[(k + 1) % all.length]?.focus ()
      else if (e.key === 'ArrowUp') all[k > 0 ? k - 1 : all.length - 1]?.focus ()
      else if (e.key === 'Enter') all[k]?.click ()
      else return
      e.preventDefault () ; return
    }
    const key = keyOf (e)
    // the front window's, and else the main one's
    const front = shown.at (-1), of = (win) => items.findIndex ((c, k) => c.shortCut && !c.off && ordered (c.shortCut) === key && windowOf (k) === win)
    let hit = of (front)
    if (hit < 0 && !front?.modal) hit = of (items[0])
    if (hit > 0) { e.preventDefault () ; tell (hit, 'Click') ; return }
    const press = (which) => {
      const b = items.find ((c, k) => c[which] && !c.off && !c.dead && c.el.offsetParent && windowOf (k) === front)
      if (!b) return
      // a field that has changed says so, and keeps the keyboard, as on the desktop
      const was = document.activeElement
      e.preventDefault () ; aside = true ; was?.blur?.() ; was?.focus?.({ preventScroll: true }) ; aside = false
      b.el.click ()
    }
    if (key === 'Enter' && !['BUTTON', 'TEXTAREA'].includes (e.target.tagName)) press ('isDefault')
    if (key === 'Esc') press ('isCancel')
  })

  // --- windows.  The main one is part of the page, and stays.  Another is a
  // dialog element, which has the browser keep the user in it when it is
  // modal.  Before it is shown it stands aside, unseen: AutoSize measures.
  function windowOf (id) {
    let c = items[id]
    while (c && c.kind !== 'Window') c = items[c.parent]
    return c
  }
  function newWindow (text, w, h) {
    const id = items.length, win = control ('Window')
    win.id = id ; win.wide = w ; win.high = h
    // the main window is the whole page: no frame and no title bar, its
    // title the tab's; the others are dialogs, with a title to drag
    win.el = make (id === 0 ? 'section' : 'dialog', id === 0 ? 'm9-window m9-main' : 'm9-window')
    win.el.dataset.width = w ; win.el.dataset.height = h            // as the form says: the drivers ask
    const title = make ('h1', 'm9-title') ; title.id = 'm9w' + ++serial
    win.bar = make ('div', 'm9-bar') ; win.bar.setAttribute ('role', 'menubar')
    const client = win.client = win.inside = make ('div', 'm9-client')
    if (id > 0) { client.style.width = w + 'px' ; client.style.height = h + 'px' }
    win.prop.Text = [(s) => { title.textContent = s ; if (id === 0) document.title = s }, () => title.textContent]
    win.prop.Color = [(s) => { client.style.background = s }]
    win.prop.Style = [(v) => { win.el.classList.toggle ('m9-bootstrap', v === 1) }, () => +win.el.classList.contains ('m9-bootstrap')]
    win.prop.FontColor = [(s) => { client.style.color = s }]
    win.prop.FontHeight = [(v) => { client.style.fontSize = v ? Math.abs (v) + 'px' : '' }]
    win.prop.FontStyle = [(v) => { client.style.fontWeight = v & 1 ? 'bold' : '' ; client.style.fontStyle = v & 2 ? 'italic' : '' }]
    win.prop.Visible = [null, () => shown.includes (win) ? 1 : 0]
    if (id === 0) win.el.append (win.bar, client)
    else {
      win.el.setAttribute ('aria-labelledby', title.id) ; win.el.inert = true
      const top = make ('div', 'm9-head'), x = make ('button', 'm9-close', '\u00d7') ; x.type = 'button' ; x.setAttribute ('aria-label', 'Close')
      x.addEventListener ('click', () => close (win))
      top.append (title, x) ; win.el.append (top, win.bar, client)
      win.el.addEventListener ('cancel', (e) => e.preventDefault ())      // Escape is the Cancel button's
      let grab = null
      title.addEventListener ('pointerdown', (e) => { const r = win.el.getBoundingClientRect () ; grab = [e.clientX - r.left, e.clientY - r.top] ; title.setPointerCapture (e.pointerId) })
      title.addEventListener ('pointermove', (e) => { if (grab && title.hasPointerCapture (e.pointerId)) putAt (win, e.clientX - grab[0], e.clientY - grab[1]) })
      title.addEventListener ('pointerup', () => { grab = null })
    }
    for (const what of ['pointerdown', 'focusin']) win.el.addEventListener (what, () => { if (shown.includes (win)) raise (win) }, true)
    items.push (win)
    win.prop.Text[0] (text)
    root.append (win.el)
    return win
  }
  // the title stays where it can be reached
  const putAt = (win, x, y) => Object.assign (win.el.style, {
    left: Math.min (Math.max (x, 40 - win.el.offsetWidth), innerWidth - 40) + 'px', top: Math.min (Math.max (y, 0), innerHeight - 24) + 'px' })
  function raise (win) {
    const k = shown.indexOf (win) ; if (k >= 0) shown.splice (k, 1)
    shown.push (win)
    shown.forEach ((w, i) => { if (w.id > 0) w.el.style.zIndex = i + 1 })
  }
  function watch (win) {
    win.watch ??= new ResizeObserver (() => {
      const c = win.client
      if (!shown.includes (win) || (c.clientWidth === win.wide && c.clientHeight === win.high)) return
      win.wide = c.clientWidth ; win.high = c.clientHeight
      deliver (win.id, Resized)
    })
    win.watch.observe (win.client)
  }
  // the first field has the keyboard, as on the desktop
  function firstFocus (win) {
    const first = win.wanted ?? items.find ((c, k) => c.focus && c.el.offsetParent && !c.off && !c.dead && windowOf (k) === win)
    win.wanted = null
    if (first) first.focus.focus ({ preventScroll: true })
  }
  function show (win, modal) {
    if (shown.includes (win)) { raise (win) ; firstFocus (win) ; return }
    shut ()
    win.from = document.activeElement
    win.modal = modal ; win.el.inert = false
    raise (win)
    if (modal) win.el.showModal () ; else win.el.show ()
    if (!win.placed) {
      const r = items[0].el.getBoundingClientRect (), m = win.el.getBoundingClientRect ()      // over the main one
      putAt (win, Math.max (r.left + (r.width - m.width) / 2, 0), Math.max (r.top + (r.height - m.height) / 2, 0)) ; win.placed = true
    }
    watch (win) ; firstFocus (win)
  }
  // the program is asked first, and closes it with leave if it agrees
  function close (win) { if (shown.includes (win)) deliver (win.id, Ev.CloseQuery) }
  function leave (win) {
    if (going) { agreed = true ; return }
    if (!shown.includes (win)) return
    shut ()
    shown.splice (shown.indexOf (win), 1)
    if (win.id === 0) {
      // a page cannot close itself: it says that this is the end of it
      deliver (0, Ev.Closed)
      queue.push (null)
      if (!busy) over ()
      return
    }
    win.el.close () ; win.el.inert = true ; win.modal = false
    if (win.from?.isConnected) win.from.focus ({ preventScroll: true })
    deliver (win.id, Ev.Closed)
  }
  function over () {
    stopped = true
    for (const c of items) { if (c.kind === 'Timer') c.prop.Enabled[0] (0) ; if (c.kind === 'Window' && c.id > 0) c.el.remove () }
    items[0].el.replaceWith (make ('p', 'm9-over', 'The program has ended.  Reload the page to start it again.'))
  }

  // --- what is not to be seen
  function hidden (c, id) {
    const flag = (name, start) => { c[name] = start ; return [(v) => { c[name] = v !== 0 ; rebar () }, () => c[name] ? 1 : 0] }
    c.changed = rebar
    const not = (name) => [(v) => { c[name] = v === 0 ; rebar () }, () => c[name] ? 0 : 1]
    if (c.kind === 'MenuItem' || c.kind === 'Action') {
      c.prop.Enabled = not ('off') ; c.prop.Visible = not ('unseen') ; c.prop.Checked = flag ('checked', false)
      c.prop.ShortCut = [(s) => { c.shortCut = s ; rebar () }, () => c.shortCut || '']
    }
    if (c.kind === 'Action') c.prop.Hint = [(s) => { c.hint = s }, () => c.hint || '']
    if (c.kind === 'Timer') {
      let every = 1000, on = true, clock = 0
      const wind = () => { clearInterval (clock) ; if (on && every > 0) clock = setInterval (() => tell (id, 'Timer'), every) }
      c.prop.Interval = [(v) => { every = v ; wind () }, () => every]
      c.prop.Enabled = [(v) => { on = v !== 0 ; wind () }, () => on ? 1 : 0]
      wind ()
    }
    if (c.kind === 'SelectDirectoryDialog') c.prop.Title = [() => {}]        // it has no Run: a page has no folders
    // nor a folder to open in
    if (/Dialog$/.test (c.kind)) c.prop.InitialDir = [() => {}]
    // nor can it start a program: it takes what the form gives a Process, and has no Run
    if (c.kind === 'Process') for (const p of ['Executable', 'Parameters', 'CurrentDirectory', 'Environment']) c.prop[p] = [() => {}]
    if (c.kind === 'OpenDialog' || c.kind === 'SaveDialog') {
      let filter = '', ext = ''
      c.prop.Title = [(s) => { c.title = s }]
      c.prop.Filter = [(s) => { filter = s }]
      c.prop.DefaultExt = [(s) => { ext = s.replace (/^\./, '') }]
      if (c.kind === 'OpenDialog') {
        // the file is read before the program hears of it: a page cannot wait
        c.prop.Content = [null, () => c.content ?? '']
        c.prop.Run = [() => {
          const pick = make ('input') ; pick.type = 'file' ; pick.className = 'm9-file'
          pick.accept = filter.split ('|').filter ((s, k) => k % 2 === 1).join (';').split (';')
            .map ((s) => s.trim ().replace (/^\*/, '')).filter ((s) => /^\.[^*?]+$/.test (s)).join (',')
          if (filter.includes ('*.*')) pick.accept = ''
          pick.addEventListener ('change', async () => {
            const f = pick.files[0] ; pick.remove () ; if (!f) return
            c.raw = new Uint8Array (await f.arrayBuffer ()) ; c.text = f.name ; tell (id, 'Accept')
          })
          pick.addEventListener ('cancel', () => pick.remove ())
          document.body.append (pick) ; pick.click ()
        }]
      } else {
        c.prop.Run = [() => {
          // the browser asks where, or saves with the other downloads
          const box = make ('dialog', 'm9-ask'), form = make ('form') ; form.method = 'dialog'
          const l = make ('label', '', c.title || 'Save as') , field = make ('input') ; field.value = c.text || (ext ? 'untitled.' + ext : 'untitled')
          const ok = make ('button', 'm9-button', 'Save'), no = make ('button', 'm9-button', 'Cancel')
          ok.value = 'ok' ; no.value = '' ; l.append (field) ; form.append (l, ok, no) ; box.append (form)
          box.addEventListener ('close', () => {
            box.remove ()
            if (box.returnValue !== 'ok' || field.value === '') return
            c.text = field.value + (ext && !field.value.includes ('.') ? '.' + ext : '') ; tell (id, 'Accept')
          })
          document.body.append (box) ; box.showModal ()
        }]
        c.prop.Content = [(s) => {
          const a = make ('a') ; a.href = URL.createObjectURL (new Blob ([s], { type: 'text/plain' })) ; a.download = c.text || 'untitled'
          a.click () ; setTimeout (() => URL.revokeObjectURL (a.href), 10000)
        }]
      }
    }
  }

  // --- controls that come and go
  function remove (id) {
    const c = items[id], up = items[c.parent]
    if (c.kind === 'Timer') c.prop.Enabled[0] (0)
    if (c.kind === 'TabSheet') {
      const k = up.pages.indexOf (c) ; up.pages.splice (k, 1) ; c.tab.remove ()
      if (up.active === c) { up.active = null ; if (up.pages.length > 0) up.show (up.pages[Math.min (k, up.pages.length - 1)]) }
    }
    c.el?.remove ()
    items[id] = { kind: 'Gone', prop: {}, on: () => {} }
    rebar ()
  }
  function focus (id) {
    for (let c = items[id] ; c ; c = items[c.parent]) if (c.kind === 'TabSheet') items[c.parent].show (c)
    const win = windowOf (id)
    if (shown.includes (win)) items[id].focus.focus ({ preventScroll: true }) ; else win.wanted = items[id]
  }
  // Gui.Command, and the chosen text, of what is written in
  function edits (c) {
    if (!['Edit', 'Memo', 'CodeEdit'].includes (c.kind)) return
    const f = c.focus
    c.prop.SelText ??= [(s) => { f.setRangeText (s, f.selectionStart, f.selectionEnd, 'end') }, () => f.value.slice (f.selectionStart, f.selectionEnd)]
    c.prop.Command = [(v) => {
      setting = false                          // as if the user had done it
      f.focus ()
      if (v === 5) f.select () ; else if (v !== 4) document.execCommand (['undo', 'redo', 'cut', 'copy'][v])
    }]
  }

  // --- drawing: x and y are whole pixels, and a line one pixel wide is on
  // them and not between two
  function draw (c, what, x1, y1, x2, y2, s) {
    if (what === 7) {
      const dpr = window.devicePixelRatio || 1, w = Math.max (c.w, 1), h = Math.max (c.h, 1)
      c.el.width = Math.round (w * dpr) ; c.el.height = Math.round (h * dpr)
      c.pen2 = c.el.getContext ('2d') ; c.pen2.setTransform (c.el.width / w, 0, 0, c.el.height / h, 0, 0)
      const look = getComputedStyle (c.el)
      c.ink = look.color ; c.pen2.strokeStyle = c.ink ; c.pen2.lineWidth = 1 ; c.pen2.textBaseline = 'top'
      c.pen2.font = `${look.fontStyle} ${look.fontWeight} ${look.fontSize} ${look.fontFamily}`
      c.line = true ; c.fill = '' ; c.later = null
      return 0
    }
    if (what === 8) return 0
    // what is drawn after an SVG document waits for it, which is read later
    if (c.later) { c.later.push ([what, x1, y1, x2, y2, s]) ; return 0 }
    const g = c.pen2 ; if (!g) return 0          // before the first Paint: it draws then
    const half = g.lineWidth % 2 ? 0.5 : 0
    const paint = () => { if (c.fill) { g.fillStyle = c.fill ; g.fill () } ; if (c.line) g.stroke () }
    switch (what) {
    case 1: c.line = s !== '' ; if (s) g.strokeStyle = s ; g.lineWidth = Math.max (x1, 1) ; break
    case 2: c.fill = s ; break
    case 3: g.beginPath () ; g.moveTo (x1 + half, y1 + half) ; g.lineTo (x2 + half, y2 + half) ; if (c.line) g.stroke () ; break
    case 4: { const e = c.line ? half : 0, less = c.line ? 1 : 0
      g.beginPath () ; g.rect (x1 + e, y1 + e, x2 - x1 - less, y2 - y1 - less) ; paint () ; break }
    case 5: { const less = c.line ? 0.5 : 0
      g.beginPath () ; g.ellipse ((x1 + x2) / 2, (y1 + y2) / 2, Math.max (Math.abs (x2 - x1) / 2 - less, 0), Math.max (Math.abs (y2 - y1) / 2 - less, 0), 0, 0, 7) ; paint () ; break }
    case 6: g.fillStyle = c.ink ; g.fillText (s, x1, y1) ; break
    case 11: { const p = s.trim ().split (/ +/).map (v => v.split (',').map (Number))   // x,y x,y ...
      g.beginPath () ; p.forEach (([x, y], i) => i ? g.lineTo (x, y) : g.moveTo (x, y)) ; g.closePath () ; paint () ; break }
    case 14: {                                // an SVG document, as the browser draws it, at the top left
      const img = new Image (), at = c.drawn = (c.drawn || 0) + 1
      const later = c.later = []
      img.onload = () => {                    // only the latest, once it is read; then what came after it
        if (c.drawn !== at) return
        g.drawImage (img, 0, 0)
        if (c.later === later) { c.later = null ; for (const a of later) draw (c, ...a) }
      }
      img.src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent (s)
      break }
    case 12: { const p = s.trim ().split (/ +/).map (v => v.split (',').map (Number))   // x,y x,y ..., a line
      g.beginPath () ; p.forEach (([x, y], i) => i ? g.lineTo (x + half, y + half) : g.moveTo (x + half, y + half)) ; if (c.line) g.stroke () ; break }
    default: return -1
    }
    return 0
  }

  // a picture of w by h pixels, three bytes each, rows from the top, at x, y
  function pixels (c, x, y, w, h, b) {
    const g = c.pen2 ; if (!g) return 0
    if (w <= 0 || h <= 0 || b.length < 3 * w * h) return -1
    const img = new ImageData (w, h), d = img.data
    for (let i = 0, j = 0 ; i < w * h ; i++, j += 3) { d[4 * i] = b[j] ; d[4 * i + 1] = b[j + 1] ; d[4 * i + 2] = b[j + 2] ; d[4 * i + 3] = 255 }
    const off = document.createElement ('canvas') ; off.width = w ; off.height = h
    off.getContext ('2d').putImageData (img, 0, 0)
    g.drawImage (off, x, y)
    return 0
  }

  // the frame round what is chosen on a Surface, with no handles, a window's
  // or all eight; they stay inside the form
  function frame (c, x, y, w, h, how) {
    const W = c.inside.clientWidth, H = c.inside.clientHeight, parts = [], within = (v, most) => Math.min (Math.max (v, 0), Math.max (most, 0))
    const part = (name, l, t, w, h) => { const el = make ('div', name) ; place (el, l, t, w, h) ; parts.push (el) ; return el }
    if (w > 0 && h > 0) {
      const l = Math.max (x - 1, 0), t = Math.max (y - 1, 0)
      part ('m9-frame', l, t, Math.min (x + w, W - 1) - l + 1, Math.min (y + h, H - 1) - t + 1)
      for (let k = 1 ; k <= 8 ; k++) {
        const n = k > 4 ? k : k - 1, dx = n % 3, dy = Math.floor (n / 3)
        if (how === 0 || (how === 1 && (dx === 0 || dy === 0 || dx + dy < 3))) continue
        const g = part ('m9-grip', within (x + (w * dx >> 1) - 3, W - 7), within (y + (h * dy >> 1) - 3, H - 7), 7, 7)
        g.dataset.grip = k
        g.style.cursor = dx === 1 ? 'ns-resize' : dy === 1 ? 'ew-resize' : dx === dy ? 'nwse-resize' : 'nesw-resize'
      }
    }
    c.frameParts = parts
    c.focus.replaceChildren (...parts, ...(c.markParts ?? []))
    return 0
  }

  // the corners of each place on a line of s, x y w h: what is chosen with others
  function marks (c, s) {
    const W = c.inside.clientWidth, H = c.inside.clientHeight, within = (v, most) => Math.min (Math.max (v, 0), Math.max (most, 0))
    const parts = []
    for (const line of s.split ('\n')) {
      const [x, y, w, h] = line.split (' ').map (Number) ; if (line.split (' ').length !== 4) continue
      for (let k = 0 ; k < 4 ; k++) {
        const el = make ('div', 'm9-mark') ; place (el, within (x + (k % 2) * w - 2, W - 5), within (y + (k >> 1) * h - 2, H - 5), 5, 5) ; parts.push (el)
      }
    }
    c.markParts = parts
    c.focus.replaceChildren (...(c.frameParts ?? []), ...parts)
    return 0
  }

  // where what stands in a control begins, on its Surface
  function insideOf (c) {
    let s = c
    while (s && s.kind !== 'Surface') s = items[s.parent]
    const el = c.inside ?? c.el, r = el.getBoundingClientRect (), o = (s ?? c).el.getBoundingClientRect ()
    return [Math.round (r.left - o.left) + el.clientLeft, Math.round (r.top - o.top) + el.clientTop]
  }
  // the page whose tab is at a place of the Surface, or 0
  function tabAt (c, x, y) {
    const s = c.dead.el.getBoundingClientRect (), X = s.left + x, Y = s.top + y
    const page = c.pages.find ((p) => { const b = p.tab.getBoundingClientRect () ; return X >= b.left && X < b.right && Y >= b.top && Y < b.bottom })
    return page ? items.indexOf (page) : 0
  }

  function repaint () {
    const now = [...asked] ; asked.clear ()
    for (const id of now) deliver (id, Ev.Paint)
  }

  // a property by its number: [set, get], or nothing
  const propOf = (c, prop) => items[c]?.prop[Props[prop]]
  const during = (work) => { const was = setting ; setting = true ; try { return work () } finally { setting = was } }
  const textAt = (c, prop, i, j) => {
    if (Props[prop] === 'Content' && items[c]?.raw) return items[c].raw
    const p = propOf (c, prop) ; return p && p[1] ? toUtf8.encode (p[1] (i, j)) : null
  }

  const gui = {
    open (p, n, w, h) {
      if (items.length > 0) return -1
      const win = newWindow (str (p, n), w, h)
      win.prop.Key = [null, () => pressed]
      // a page may write the clipboard, not read it: it keeps what it wrote, or what was pasted
      win.prop.Clip = [(s) => { clip = s ; navigator.clipboard?.writeText (s).catch (() => {}) }, () => clip]
      // Data's: a request to the server the page came from, with the token in the address's fragment;
      // the answer comes to control i as Answer, and is kept for it until the next
      win.prop.Fetch = [(s, i) => {
        const at = s.indexOf ('\n'), token = location.hash.slice (1)
        const done = (t) => { answers.set (i, t) ; tell (i, 'Answer') }
        fetch (s.slice (0, at), { method: 'POST', headers: { 'X-M9-Token': token, 'Content-Type': 'application/json' }, body: s.slice (at + 1) })
          .then ((r) => r.text ()).then (done, (e) => done (JSON.stringify ({ error: 'the server cannot be reached: ' + e.message })))
      }, null]
      win.prop.Answer = [null, (i) => answers.get (i) ?? '']
      // a file beside the page, its bytes one character each, for Gui.Bytes; nothing when it is not there
      win.prop.Get = [(s, i) => {
        const done = (t) => { answers.set (i, t) ; tell (i, 'Answer') }
        fetch (s).then ((r) => r.ok ? r.arrayBuffer () : new ArrayBuffer (0)).then ((b) => {
          const u = new Uint8Array (b), part = []
          for (let k = 0 ; k < u.length ; k += 32768) part.push (String.fromCharCode.apply (null, u.subarray (k, k + 32768)))
          done (part.join (''))
        }, () => done (''))
      }, null]
      win.prop.Dark = [null, () => matchMedia ('(prefers-color-scheme: dark)').matches ? 1 : 0]
      win.prop.Focus = [null, () => { const e = document.activeElement?.closest?.('[data-control]') ; return e ? Number (e.dataset.control) : 0 }]
      document.addEventListener ('paste', (e) => { clip = e.clipboardData?.getData ('text') ?? clip })
      win.prop.MouseX = [null, () => mouse.x] ; win.prop.MouseY = [null, () => mouse.y]
      win.prop.Grip = [null, () => mouse.grip]
      win.prop.MouseButton = [null, () => mouse.button] ; win.prop.Moved = [null, () => moved.by]
      win.el.style.visibility = 'hidden'       // it is there, so that AutoSize can be measured; show makes it seen
      return 0
    },
    add (kind, parent, p, n, x, y, w, h) {
      if (kind === 0) return newWindow (str (p, n), w, h).id
      const into = items[parent]
      if (!into || !(kind > 0 && kind < Kinds.length)) return -1
      return during (() => {
        const c = control (Kinds[kind]), id = items.length
        c.parent = parent
        c.dead = into.kind === 'Surface' ? into : into.dead        // it is only seen
        items.push (c)
        if (!c.el) { hidden (c, id) }
        else {
          c.el.dataset.control = id
          c.w = w ; c.h = h
          if (c.kind !== 'TabSheet' && c.kind !== 'ToolButton') place (c.el, x, y, w, h)
          if (c.kind === 'Label') c.el.setAttribute ('aria-live', 'polite')   // a result is read out
          if (c.radio) {
            c.radio.name = 'm9p' + parent      // one of those that stand together
          }
          into.inside.append (c.el)
          if (c.kind === 'TabSheet') into.take (c)
        }
        listen (id, c)
        if (c.prop.Text) c.prop.Text[0] (str (p, n))
        if (c.el) {
          c.prop.PopupMenu = [(m) => {
            c.el.addEventListener ('contextmenu', (e) => { e.preventDefault () ; e.stopPropagation () ; drop (m, e.pageX, e.pageY) })
          }]
        }
        if (c.kind === 'PageControl')
          c.prop.ActivePage = [(v) => { if (items[v]) c.show (items[v]) }, () => c.active ? items.indexOf (c.active) : 0]
        if (c.dead) {
          if (c.inside) { c.prop.InsideX = [null, () => insideOf (c)[0]] ; c.prop.InsideY = [null, () => insideOf (c)[1]] }
          if (c.pages) c.prop.Tab = [null, (i) => tabAt (c, i % 32768, Math.floor (i / 32768))]
        }
        c.prop.Remove = [() => remove (id)]
        if (c.focus && !c.dead) { c.prop.Focus = [() => focus (id)] ; edits (c) }
        rebar ()
        return id
      })
    },
    bounds (c, x, y, w, h) {
      if (c === 0 || !items[c]?.el) return -1
      items[c].w = w ; items[c].h = h
      if (items[c].kind !== 'TabSheet' && items[c].kind !== 'ToolButton') place (items[c].el, x, y, w, h)
      return 0
    },
    width: (c) => items[c]?.wide ?? 0,
    height: (c) => items[c]?.high ?? 0,
    set_str (c, prop, i, j, p, n) {
      const f = propOf (c, prop) ; if (!f || !f[0]) return -1
      const s = str (p, n) ; during (() => f[0] (s, i, j)) ; return 0
    },
    str_len (c, prop, i, j) { const b = textAt (c, prop, i, j) ; return b ? b.length : -1 },
    str (c, prop, i, j, p, cap) {
      const b = textAt (c, prop, i, j)?.subarray (0, cap) ; if (!b) return -1
      bytes (p, b.length).set (b)
      return b.length
    },
    set_int (c, prop, i, v) {
      const f = propOf (c, prop) ; if (!f || !f[0]) return -1
      during (() => f[0] (v, i)) ; return 0
    },
    int (c, prop, i) {
      if (Props[prop] === 'WantW' || Props[prop] === 'WantH') return items[c]?.want ? items[c].want (i)[prop - 104] : NoValue
      const f = propOf (c, prop) ; return f && f[1] ? f[1] (i) : NoValue
    },
    draw (c, what, x1, y1, x2, y2, p, n) {
      if (what === 9 && items[c]?.kind === 'Surface') return frame (items[c], x1, y1, x2, y2, n)
      if (what === 10 && items[c]?.kind === 'Surface') return marks (items[c], str (p, n))
      const it = items[c] ; if (it?.el?.tagName !== 'CANVAS') return -1
      if (what === 0) { if (asked.size === 0) requestAnimationFrame (repaint) ; asked.add (c) ; return 0 }
      if (what === 13) return pixels (it, x1, y1, x2, y2, bytes (p, n))
      return draw (it, what, x1, y1, x2, y2, str (p, n))
    },
    window (c, what, by) {
      const win = items[c] ; if (win?.kind !== 'Window') return -1
      if (what === 3) close (win) ; else if (what === 4) leave (win) ; else show (win, what === 2)
      return 0
    },
    show () {
      if (items.length === 0) return -1
      items[0].el.style.visibility = ''
      raise (items[0]) ; watch (items[0])
      // once the program is parked and can hear of it
      setTimeout (() => { if (shown.length === 1 && !root.contains (document.activeElement)) firstFocus (items[0]) })
      addEventListener ('beforeunload', (e) => {
        if (stopped || busy) return
        going = true ; agreed = false ; deliver (0, Ev.CloseQuery) ; going = false
        if (!agreed) e.preventDefault ()       // the browser asks whether to stay
      })
      addEventListener ('pagehide', () => { if (!stopped) deliver (0, Ev.Closed) }, { once: true })
      return 1                                 // the page delivers
    },
    park () { throw new Parked () },
  }

  // What wasi-libc asks of its host.  Output goes to the console; there
  // are no files, no arguments and no environment.
  const pending = { 1: '', 2: '' }
  const wasi = {
    fd_write (fd, iovs, count, done) {
      if (fd !== 1 && fd !== 2) return EBADF
      let total = 0
      for (let i = 0 ; i < count ; i++) {
        const p = view ().getUint32 (iovs + 8 * i, true), n = view ().getUint32 (iovs + 8 * i + 4, true)
        pending[fd] += str (p, n) ; total += n
      }
      const lines = pending[fd].split ('\n') ; pending[fd] = lines.pop ()
      for (const l of lines) { if (fd === 2) { said += l + '\n' ; console.error (l) } else console.log (l) }
      view ().setUint32 (done, total, true)
      return 0
    },
    fd_fdstat_get (fd, p) {
      if (fd > 2) return EBADF
      bytes (p, 24).fill (0) ; view ().setUint8 (p, 2)       // a character device
      return 0
    },
    fd_prestat_get: () => EBADF,
    environ_sizes_get (a, b) { view ().setUint32 (a, 0, true) ; view ().setUint32 (b, 0, true) ; return 0 },
    environ_get: () => 0,
    args_sizes_get (a, b) { view ().setUint32 (a, 0, true) ; view ().setUint32 (b, 0, true) ; return 0 },
    args_get: () => 0,
    clock_time_get (id, precision, p) {
      const ms = id === 0 ? Date.now () : performance.now ()
      view ().setBigUint64 (p, BigInt (Math.round (ms * 1e6)), true)
      return 0
    },
    random_get (p, n) {
      for (let i = 0 ; i < n ; i += 65536) crypto.getRandomValues (bytes (p + i, Math.min (65536, n - i)))
      return 0
    },
    proc_exit (code) { throw new Exit (code) },
  }

  const module = await WebAssembly.compileStreaming (fetch (url))
  for (const { module: m, name } of WebAssembly.Module.imports (module))
    if (m === 'wasi_snapshot_preview1' && !(name in wasi)) wasi[name] = () => ENOSYS   // it fails, as on a full disk

  wasm = (await WebAssembly.instantiate (module, { m9gui: gui, wasi_snapshot_preview1: wasi })).exports
  try {
    wasm._initialize ()
    const code = wasm.m9gui_main ()
    if (code !== 0) stop ('exit status ' + code)     // it ended before Run
  } catch (e) {
    if (e instanceof Parked) return                  // Run: the page has it now
    if (e instanceof Exit && e.code === 0) { stopped = true ; return }
    stop (e)
  }
}
