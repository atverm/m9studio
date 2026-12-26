// studio.js is the designer's page.  It draws the form and turns gestures
// into edits.  What an edit does to a form is decided in M9, by
// src/Designer.m9: the page sends the form's text and one edit, and gets
// the new text and where everything is.  So undo is a list of texts.
import { control } from '/gui/gui.js'

const $ = (id) => document.getElementById (id)
const token = location.hash.slice (1)
const Grid = 8

let name = '', form = '', model = [], picked = ''
let diskForm = '', diskCode = '', newCode = ''                 // what the files held when we last knew
let past = [], future = [], lastKey = '', lastTime = 0
let placing = '', tab = 'props', handlers = []
let badLine = 0
let program = '', forms = []                      // the program, and a project's forms
const others = new Map ()                         // the forms that are open and not on the screen
let classes = {}                                 // Catalog, by name
const turned = {}                                // the page each PageControl shows here
const pictures = {}                              // file -> address, once it is read

// ---- asking the server ----

async function ask (what, body, about = name) {
  const r = await fetch ('/api/' + what, { method: 'POST', headers: { 'X-M9-Token': token, 'X-M9-Form': about },
    body: typeof body === 'string' ? body : JSON.stringify (body ?? {}) })
  if (r.status === 403) throw new Error ('this page is from an earlier session, or its form was taken out of the project: open the address m9studio.sh printed')
  if (!r.ok) throw new Error ('the designer answered ' + r.status + ': ' + await r.text ())
  return r.json ()
}

// One at a time, in order: an edit is made on the form the one before left.
let queue = Promise.resolve ()
function inTurn (f) {
  const done = queue.then (f)
  queue = done.catch ((e) => status (e instanceof TypeError ? 'the designer does not answer: is m9studio.sh still running?' : e.message, true))
  return queue
}

function status (text, bad) { $ ('status').textContent = text ; $ ('status').style.color = bad ? 'var(--bad)' : '' }

// ---- the form ----

const at = (n) => model.find ((c) => c.name === n)
const root = () => model[0]
const kind = (c) => classes[c === root () ? 'Window' : c.class]
const holds = (c) => kind (c).holds.length > 0
const holdsSeen = (c) => holds (c) && kind (c).visible       // it can hold what has a place
const seen = (c) => c === root () || kind (c).visible

function take (r) { form = r.form ; model = r.model ; picked = r.select ; draw () }

// An edit.  key joins quick repeats, such as a held arrow key, into one undo.
// An edit names a control as it is called on the screen, and may wait while
// the ones before it are answered: a rename among those renames it there.
const waiting = new Set ()
function edit (e, key = '') {
  e = { ...e }
  waiting.add (e)
  const before = picks
  return inTurn (async () => {
    const r = await ask ('edit', { form, ...Object.fromEntries (Object.entries (e).map (([k, v]) => [k, String (v)])) })
    if (r.error) { status (r.error, true) ; draw () ; return false }
    if (r.form !== form) {
      const now = Date.now ()
      if (!(key && key === lastKey && now - lastTime < 1000)) past.push ({ form, picked })
      lastKey = key ; lastTime = now
      future = []
    }
    status ('')
    if (e.op === 'rename') {
      const from = e.name
      for (const w of waiting) {
        if (w === e) continue
        if (w.name === from) w.name = r.select
        if (w.op === 'reparent' && w.value === from) w.value = r.select
      }
      if (shownOf === from) shownOf = r.select
      if (picked === from) picked = r.select
    }
    // what was chosen while the answer was on its way stays chosen
    if (picks !== before && r.model.some ((c) => c.name === picked)) r.select = picked
    take (r)
    return true
  }).finally (() => waiting.delete (e))
}

function travel (from, to) {
  return inTurn (async () => {
    if (from.length === 0) return
    const there = from.pop ()
    const r = await ask ('edit', { op: 'open', form: there.form })
    if (r.error) { status (r.error, true) ; return }
    to.push ({ form, picked })
    lastKey = ''
    take (r)
    pick (at (there.picked) ? there.picked : root ().name)
  })
}
const undo = () => travel (past, future), redo = () => travel (future, past)

let picks = 0
function pick (n) { picks++ ; picked = n ; draw () }

// the page of a PageControl that is up: the one with the chosen control,
// else the one that was up before, else the first
function pageOf (c) {
  const pages = model.filter ((k) => k.parent === c.name)
  for (let p = at (picked) ; p && p !== root () ; p = at (p.parent)) if (p.parent === c.name) turned[c.name] = p.name
  return pages.find ((p) => p.name === turned[c.name]) || pages[0]
}
const turnedAway = (c) => { const p = at (c.parent) ; return p?.class === 'PageControl' && pageOf (p) !== c }

// where a control's corner is, in the form
function corner (c) {
  let x = 0, y = 0
  for (let p = c ; p && p !== root () ; p = at (p.parent)) {
    x += p.x ; y += p.y
    const o = at (p.parent)
    if (o && o !== root ()) { x += kind (o).x ; y += kind (o).y }     // where its inside begins
  }
  return { x, y }
}

// the control under a point of the form: the last one drawn there
function under (x, y, only = () => true) {
  let c = root ()
  for (;;) {
    const i = corner (c), o = c === root () ? i : { x: i.x + kind (c).x, y: i.y + kind (c).y }
    const next = model.filter ((k) => k.parent === c.name && seen (k) && !turnedAway (k) && only (k)
      && x >= o.x + k.x && x < o.x + k.x + k.w && y >= o.y + k.y && y < o.y + k.y + k.h).pop ()
    if (!next) return c
    c = next
  }
}

// ---- drawing ----

const box = (el, x, y, w, h) => { Object.assign (el.style, { left: x + 'px', top: y + 'px', width: w + 'px', height: h + 'px' }) ; return el }

function draw () {
  if (!root ()) return
  drawForm () ; drawTray () ; drawTree () ; drawProps () ; marks ()
  const dirty = form !== diskForm || code () !== diskCode
  const called = forms.length > 0 ? program + ': ' + name : name
  $ ('title').textContent = (dirty ? '• ' : '') + called
  document.title = (dirty ? '• ' : '') + called + ' – M9 Studio'
  $ ('undo').disabled = past.length === 0
  $ ('redo').disabled = future.length === 0
  for (const b of ['earlier', 'later', 'remove']) $ (b).disabled = picked === root ().name
}

const clipped = new Set ()          // controls whose text does not fit

function drawForm () {
  const f = root (), win = $ ('window'), client = win.querySelector ('.m9-client')
  const look = Object.fromEntries (f.look)
  win.querySelector ('.m9-title').textContent = look.Text ?? ''
  client.style.width = f.w + 'px' ; client.style.height = f.h + 'px'
  Object.assign ($ ('surface').style, { backgroundColor: look.Color ?? '', color: look.FontColor ?? '', fontSize: look.FontHeight ? Math.abs (look.FontHeight) + 'px' : '' })
  const main = model.find ((c) => c.class === 'MainMenu')
  win.querySelector ('.m9-bar').replaceChildren (...model.filter ((c) => main && c.parent === main.name).map ((c) => {
    const b = document.createElement ('button') ; b.className = 'm9-top' ; b.textContent = Object.fromEntries (c.look).Text ; b.dataset.menu = c.name
    b.onclick = () => pick (c.name) ; b.ondblclick = () => activate (c.name)
    return b
  }))
  const made = { [f.name]: { inside: $ ('surface') } }
  $ ('surface').replaceChildren ()
  for (const c of model.slice (1)) {
    const row = c.class === 'ToolButton'                   // the bar places it
    if (!seen (c) && !row) continue
    const g = control (c.class) ; made[c.name] = g
    g.el.dataset.control = c.name
    if (c.class !== 'TabSheet' && !row) box (g.el, c.x, c.y, c.w, c.h)
    for (const el of [g.el, ...g.el.querySelectorAll ('*')]) el.tabIndex = -1
    const into = made[c.parent]
    into.inside.append (g.el)
    if (c.class === 'TabSheet') { into.take (g) ; if (!turnedAway (c)) into.show (g) }
    dress (g, c)
  }
  clipped.clear ()
  for (const c of model.slice (1)) {
    if (c.class !== 'Label' && c.class !== 'Button') continue
    const el = made[c.name].el
    if (el.offsetParent && (el.scrollWidth > el.clientWidth + 1 || el.scrollHeight > el.clientHeight + 1)) clipped.add (c.name)
  }
}

// how a control looks, by the setters a page has.  What is hidden when the
// program starts, or cannot be used, is still to be seen here.
function dress (g, c) {
  for (const [prop, v] of c.look) {
    if (prop === 'Visible') { g.el.classList.add ('unseen') ; continue }
    if (prop === 'Enabled') { g.el.classList.add ('m9-off') ; continue }
    if (prop === 'Picture') { picture (v).then ((url) => { if (url) g.prop.Picture[0] (url) }) ; continue }
    if (prop === 'ColWidths') { v.forEach ((w, k) => g.prop.Width[0] (w, k)) ; continue }
    g.prop[prop]?.[0] (v)
  }
  if (c.class === 'Chart') g.el.setAttribute ('title', 'the program gives it its series')
  if (c.class === 'MapChart') g.el.setAttribute ('title', 'the program gives it its markers')
  if (c.class === 'PlotChart') g.el.setAttribute ('title', 'the program gives it its figure')
}

async function picture (file) {
  if (!(file in pictures)) {
    const r = await ask ('picture', { file })
    pictures[file] = r.error ? '' : 'data:' + r.type + ';base64,' + r.data
    if (r.error) say (r.error, 'bad')
  }
  return pictures[file]
}

// what has no place in the form stands below it
function drawTray () {
  const tops = model.filter ((c) => c !== root () && !seen (c) && at (c.parent) === root ())
  const current = (c) => { let p = at (picked) ; while (p && p !== root () && p.name !== c) p = at (p.parent) ; return p?.name === c }
  if (same ('tray', tops.map ((c) => c.name + ' ' + c.class).join (' '))) {
    for (const b of $ ('tray').children) b.setAttribute ('aria-current', current (b.dataset.name))
    return
  }
  $ ('tray').replaceChildren (...tops.map ((c) => {
    const b = document.createElement ('button') ; b.dataset.name = c.name
    b.append (c.name) ; const small = document.createElement ('small') ; small.textContent = c.class ; b.append (small)
    b.setAttribute ('aria-current', current (c.name))
    b.onclick = () => pick (c.name) ; b.ondblclick = () => activate (c.name)
    return b
  }))
}

// the frame and grips of the chosen control
function marks () {
  const c = at (picked), glass = $ ('glass')
  glass.replaceChildren ()
  if (!c || !seen (c)) return
  const o = corner (c), whole = c === root ()
  const frame = box (document.createElement ('div'), o.x, o.y, c.w, c.h)
  frame.className = 'picked'
  for (const [dx, dy] of [[0, 0], [1, 0], [2, 0], [0, 1], [2, 1], [0, 2], [1, 2], [2, 2]]) {
    if (c.class === 'TabSheet') continue                              // it is as large as what holds it
    if (whole && (dx === 0 || dy === 0 || dx + dy < 3)) continue      // a window grows to the right and down
    const g = document.createElement ('div')
    g.className = 'grip' ; g.dataset.dx = dx ; g.dataset.dy = dy
    g.style.left = dx * 50 + '%' ; g.style.top = dy * 50 + '%'
    g.style.cursor = dx === 1 ? 'ns-resize' : dy === 1 ? 'ew-resize' : dx === dy ? 'nwse-resize' : 'nesw-resize'
    frame.append (g)
  }
  glass.append (frame)
}

// The buttons are made anew only when the components are others: a click
// on one, right after a value was typed, sets the value first, and lost
// its button between the mouse's going down and its coming up.
const kept = new Map ()
function same (id, what) {
  if (kept.get (id) === what) return true
  kept.set (id, what) ; return false
}
const note = (c) => c === root () ? 'form' : c.class + (clipped.has (c.name) ? ' ⚠ text does not fit' : '')

function drawTree () {
  const list = $ ('tree'), had = list.contains (document.activeElement)
  if (same ('tree', model.map ((c) => [c.name, c.class, c.parent]).join (' '))) {
    for (const b of list.querySelectorAll ('button')) {
      b.setAttribute ('aria-current', b.dataset.name === picked)
      b.lastChild.textContent = note (at (b.dataset.name))
      if (b.dataset.name === picked) { if (!same ('scrolled', picked)) { b.scrollIntoView ({ block: 'nearest' }) ; if (had) b.focus () } }
    }
    return
  }
  list.replaceChildren ()
  const add = (c, depth) => {
    const li = document.createElement ('li'), b = document.createElement ('button')
    b.style.paddingLeft = 8 + depth * 16 + 'px'
    b.dataset.name = c.name
    b.setAttribute ('aria-current', c.name === picked)
    b.append (c.name)
    const s = document.createElement ('small')
    s.textContent = note (c)
    b.append (s)
    b.onclick = () => { pick (c.name) }
    b.ondblclick = () => { activate (c.name) }
    if (c !== root ()) {
      b.draggable = true
      b.ondragstart = (e) => { e.dataTransfer.setData ('text/x-m9-control', c.name) ; e.dataTransfer.effectAllowed = 'move' }
    }
    if (holds (c)) {
      b.ondragover = (e) => { e.preventDefault () ; b.classList.add ('into') }
      b.ondragleave = () => b.classList.remove ('into')
      b.ondrop = (e) => {
        e.preventDefault () ; b.classList.remove ('into')
        const n = e.dataTransfer.getData ('text/x-m9-control')
        if (n && n !== c.name) edit ({ op: 'reparent', name: n, value: c.name })
      }
    }
    li.append (b) ; list.append (li)
    for (const k of model) if (k.parent === c.name) add (k, depth + 1)
    if (c.name === picked) { same ('scrolled', picked) ; b.scrollIntoView ({ block: 'nearest' }) ; if (had) b.focus () }
  }
  add (root (), 0)
}

// ---- the Object Inspector ----

const Styles = ['Bold', 'Italic', 'Underline', 'StrikeOut']
const Sides = ['Left', 'Top', 'Right', 'Bottom']
let shownFor = '', shownOf = ''                    // the rows there are, and whose they are

function setProp (n, prop, value) {
  if (prop === 'Name') return edit ({ op: 'rename', name: n, value })
  return edit ({ op: 'set', name: n, prop, value })
}

// The rows are made anew when another control is chosen, and else only
// brought up to date: a field being typed in keeps its text and focus.
function drawProps () {
  const c = at (picked)
  if (!c) return
  const rows = c.props.filter (([, , kind]) => (kind === 'event') === (tab === 'events'))
  const what = c.class + ' ' + tab + ' ' + rows.map ((r) => r[0] + (r[3] ?? '')).join ()
  const focus = $ ('props').contains (document.activeElement) ? document.activeElement.dataset.prop : ''
  if (what !== shownFor || c.name !== shownOf) {
    shownFor = what ; shownOf = c.name
    $ ('props').replaceChildren (...rows.map (([p, , kind, choices]) => row (p, kind, choices)))
    if (rows.length === 0) $ ('props').innerHTML = '<p class="none">This ' + (c === root () ? 'form' : c.class) + ' has no ' + tab + '.</p>'
    if (focus) $ ('props').querySelector ('[data-prop="' + focus + '"]')?.focus ()
  }
  for (const [p, value, kind] of rows) {
    const el = $ ('props').querySelector ('[data-row="' + p + '"]')
    if (kind === 'anchors' || kind === 'style') { for (const b of el.querySelectorAll ('input')) b.checked = value.includes (b.dataset.side) ; continue }
    if (kind === 'color') el.querySelector ('[type=color]').value = value || '#808080'
    const f = el.querySelector ('input:not([type=color]), select, textarea')
    if (f === document.activeElement && 'was' in f.dataset && f.value !== f.dataset.was) continue
    f.value = value ; f.dataset.was = value ; f.classList.remove ('bad')
  }
}

function row (p, kind, choices) {
  const div = document.createElement ('div'), id = 'prop-' + p.replace ('.', '-')
  div.className = 'prop' ; div.dataset.row = p
  const label = document.createElement (kind === 'anchors' || kind === 'style' ? 'span' : 'label')
  label.textContent = p ; label.title = p ; label.className = 'label'
  div.append (label)
  if (kind === 'anchors' || kind === 'style') {
    const all = kind === 'style' ? Styles : Sides
    const set = document.createElement ('div')
    set.className = 'anchors' ; set.setAttribute ('role', 'group') ; set.setAttribute ('aria-label', p)
    for (const side of all) {
      const l = document.createElement ('label'), b = document.createElement ('input')
      b.type = 'checkbox' ; b.dataset.side = side ; b.dataset.prop = p ; l.title = side
      b.setAttribute ('aria-label', (kind === 'style' ? '' : 'Anchor ') + side)
      b.onchange = () => setProp (shownOf, p, '[' + all.filter ((s) => set.querySelector ('[data-side=' + s + ']').checked).join (', ') + ']')
      l.append (b, side[0]) ; set.append (l)
    }
    div.append (set)
    return div
  }
  label.htmlFor = id
  let f
  if (kind === 'choice') {
    f = document.createElement ('select')
    for (const a of choices) f.append (new Option (a === '' ? '(none)' : a, a))
  } else if (kind === 'lines') {
    f = document.createElement ('textarea') ; f.rows = 3 ; f.title = 'One to a line; Ctrl+Enter is done'
  } else {
    f = document.createElement ('input')
    if (kind === 'number') f.inputMode = 'numeric'
    if (kind === 'event') f.setAttribute ('list', 'handlers')
    if (kind === 'name' && shownOf === root ().name) f.readOnly = true
  }
  f.id = id ; f.dataset.prop = p
  const commit = async () => {
    const value = f.value
    if (value === f.dataset.was) return
    f.dataset.was = value
    const ok = await setProp (shownOf, p, value)
    if (!ok && document.body.contains (f)) { f.value = value ; f.dataset.was = NaN ; f.classList.add ('bad') }
  }
  f.onchange = commit
  f.onkeydown = (e) => {
    if (e.key === 'Enter' && (kind !== 'lines' || e.ctrlKey)) { e.preventDefault () ; if (kind === 'event' && !f.value) handle (shownOf, p) ; else commit () }
    if (e.key === 'Escape') { f.value = at (shownOf).props.find ((q) => q[0] === p)[1] ; f.dataset.was = f.value ; f.classList.remove ('bad') ; e.stopPropagation () }
  }
  if (kind === 'event') {
    const w = document.createElement ('div'), b = document.createElement ('button')
    w.className = 'event'
    b.textContent = '…' ; b.title = 'Go to the handler, and make it when there is none'
    b.setAttribute ('aria-label', p + ': go to the handler')
    b.onclick = () => handle (shownOf, p, f.value)
    f.ondblclick = () => handle (shownOf, p, f.value)
    w.append (f, b) ; div.append (w)
  } else if (kind === 'color') {
    const w = document.createElement ('div'), b = document.createElement ('input')
    w.className = 'event' ; b.type = 'color' ; b.setAttribute ('aria-label', p + ': pick one')
    b.onchange = () => { f.value = b.value ; commit () }
    w.append (f, b) ; div.append (w)
  } else div.append (f)
  return div
}

// ---- handlers ----

function knowHandlers (list) {
  handlers = list
  $ ('handlers').replaceChildren (...list.map ((h) => new Option (h.name)))
}

// Goes to the handler of an event, making it where there is none.
async function handle (n, prop, typed = '') {
  const c = at (n)
  const wanted = typed || c.props.find ((q) => q[0] === prop)[1] || n + prop.slice (2)
  let line = 0, made = false
  await inTurn (async () => {
    const had = $ ('code').value
    const r = await ask ('handler', { code: had, add: wanted })
    if (r.error) { say (r.error, 'bad') ; status ('the code cannot be read; nothing was added', true) ; return }
    made = r.code !== had
    if (made) setCode (r.code)
    knowHandlers (r.handlers)
    line = r.handlers.find ((h) => h.name === wanted)?.line ?? 0
    if (line === 0) status (wanted + ' is a procedure with other parameters than a handler has', true)
  })
  if (line === 0) return
  if (await setProp (n, prop, wanted) === false) return
  goto (made ? line - 1 : line, 3)
}

function activate (n) {
  const c = at (n)
  if (c.event) handle (n, c.event)
  else status ('a ' + c.class + ' has no events')
}

// ---- gestures on the form ----

const snap = (v, e) => e.altKey ? Math.round (v) : Math.round (v / Grid) * Grid

function point (e) {
  const r = $ ('glass').getBoundingClientRect ()
  return { x: e.clientX - r.left, y: e.clientY - r.top }
}

// the TabSheet whose tab is under the mouse
function tabAt (e) {
  for (const t of $ ('surface').querySelectorAll ('.m9-tab')) {
    const b = t.getBoundingClientRect ()
    if (!t.offsetParent || e.clientX < b.left || e.clientX >= b.right || e.clientY < b.top || e.clientY >= b.bottom) continue
    const holder = t.closest ('[data-control]').dataset.control, k = [...t.parentNode.children].indexOf (t)
    return model.filter ((c) => c.parent === holder)[k].name
  }
  return ''
}

let drag = null
$ ('glass').addEventListener ('pointerdown', (e) => {
  if (e.button !== 0 || !root ()) return
  const p = point (e), glass = $ ('glass')
  glass.focus ({ preventScroll: true })
  e.preventDefault ()
  if (placing) {
    const into = under (p.x, p.y, holdsSeen), o = corner (into)
    drag = { how: 'place', from: p, into, o: into === root () ? o : { x: o.x + kind (into).x, y: o.y + kind (into).y } }
  } else if (e.target.classList.contains ('grip')) {
    drag = { how: 'size', from: p, c: at (picked), o: corner (at (picked)), dx: +e.target.dataset.dx, dy: +e.target.dataset.dy }
  } else {
    const page = tabAt (e)
    if (page) { pick (page) ; return }
    const c = under (p.x, p.y)
    if (c.name !== picked) pick (c.name)
    drag = { how: 'move', from: p, c, o: corner (c) }
    if (c === root () || c.class === 'TabSheet') drag = null
  }
  glass.setPointerCapture (e.pointerId)
})

function ghost (x, y, w, h) {
  let g = $ ('glass').querySelector ('.ghost')
  if (!g) { g = document.createElement ('div') ; g.className = 'ghost' ; g.append (document.createElement ('span')) ; $ ('glass').append (g) }
  box (g, x, y, w, h)
  g.firstChild.textContent = drag.how === 'move' ? x - drag.o.x + drag.c.x + ', ' + (y - drag.o.y + drag.c.y) : w + ' × ' + h
}

$ ('glass').addEventListener ('pointermove', (e) => {
  if (!drag) return
  const p = point (e), dx = p.x - drag.from.x, dy = p.y - drag.from.y
  if (!drag.to && Math.abs (dx) < 4 && Math.abs (dy) < 4) return
  if (drag.how === 'place') {
    const x = snap (Math.min (p.x, drag.from.x) - drag.o.x, e), y = snap (Math.min (p.y, drag.from.y) - drag.o.y, e)
    const w = Math.max (snap (Math.abs (dx), e), 1), h = Math.max (snap (Math.abs (dy), e), 1)
    drag.to = { x, y, w, h }
    ghost (drag.o.x + x, drag.o.y + y, w, h)
    return
  }
  const c = drag.c
  let { x, y, w, h } = c
  if (drag.how === 'move') { x = snap (c.x + dx, e) ; y = snap (c.y + dy, e) }
  else {
    // the edge that is held goes to the grid, the others stay
    if (drag.dx === 0) { x = Math.min (snap (c.x + dx, e), c.x + c.w - 1) ; w = c.x + c.w - x }
    if (drag.dx === 2) w = Math.max (snap (c.x + c.w + dx, e) - c.x, 1)
    if (drag.dy === 0) { y = Math.min (snap (c.y + dy, e), c.y + c.h - 1) ; h = c.y + c.h - y }
    if (drag.dy === 2) h = Math.max (snap (c.y + c.h + dy, e) - c.y, 1)
  }
  drag.to = { x, y, w, h }
  ghost (drag.o.x - c.x + x, drag.o.y - c.y + y, w, h)
})

$ ('glass').addEventListener ('pointerup', (e) => {
  const d = drag
  drag = null
  if (!d) return
  if (d.how === 'place') {
    const to = d.to || { x: snap (d.from.x - d.o.x, e), y: snap (d.from.y - d.o.y, e), w: 0, h: 0 }
    edit ({ op: 'add', class: placing, name: d.into.name, ...to })
    if (!e.shiftKey) choose ('')                  // with Shift, another of the same
  } else if (d.to) edit ({ op: 'bounds', name: d.c.name, ...d.to })
})
$ ('glass').addEventListener ('pointercancel', () => { drag = null ; marks () })
$ ('glass').addEventListener ('dblclick', (e) => { const p = point (e) ; if (!placing) activate (under (p.x, p.y).name) })

function choose (cls) {
  placing = cls
  $ ('glass').classList.toggle ('placing', cls !== '')
  for (const b of $ ('palette').children) b.setAttribute ('aria-pressed', b.dataset.class === cls)
}
// What has no place in the form is put in the chosen control, or in the
// first around it that can hold it: there is nothing to point at.
function add (cls, place) {
  choose ('')
  return edit ({ op: 'add', class: cls, name: picked || root ().name, ...place })
}
const Tabs = {
  Standard: ['Label', 'Edit', 'Button', 'Memo', 'CheckBox', 'RadioButton', 'RadioGroup', 'ComboBox', 'ListBox', 'SpinEdit', 'DateEdit', 'ProgressBar', 'TrackBar', 'Image', 'Alert', 'Badge'],
  Containers: ['Panel', 'Card', 'GroupBox', 'PageControl', 'TabSheet', 'ScrollBox', 'Splitter', 'ToolBar', 'ToolButton', 'StatusBar'],
  Larger: ['StringGrid', 'TreeView', 'PaintBox', 'Chart', 'CodeEdit', 'Surface', 'MapChart', 'PlotChart'],
  'Not visible': ['MainMenu', 'PopupMenu', 'MenuItem', 'ActionList', 'Action', 'Timer', 'OpenDialog', 'SaveDialog', 'SelectDirectoryDialog', 'Process'],
}
function drawPalette () {
  const pointed = (cls) => classes[cls].visible && cls !== 'TabSheet'
  for (const [title, list] of Object.entries (Tabs)) {
    const t = document.createElement ('button')
    t.setAttribute ('role', 'tab') ; t.textContent = title ; t.dataset.group = title
    t.onclick = () => turn (title)
    $ ('groups').append (t)
    for (const cls of list) {
      const b = document.createElement ('button')
      b.dataset.class = cls ; b.dataset.group = title ; b.textContent = cls
      b.title = pointed (cls) ? 'Then click in the form, or drag out its size.  A double-click here puts one in the chosen control.' : 'Adds one'
      if (pointed (cls)) {
        b.onclick = () => choose (cls)
        b.ondblclick = () => add (cls, { x: Grid, y: Grid })
      } else b.onclick = () => add (cls, { x: 0, y: 0 })
      $ ('palette').append (b)
    }
  }
  $ ('palette').firstElementChild.onclick = () => choose ('')
  turn ('Standard')
}
function turn (group) {
  for (const b of $ ('groups').children) b.setAttribute ('aria-selected', b.dataset.group === group)
  for (const b of $ ('palette').children) if (b.dataset.group) b.hidden = b.dataset.group !== group
}

// ---- copy and paste: a control as it stands in a form file ----

async function copy (cut) {
  let text = ''
  const n = picked
  await inTurn (async () => {
    const r = await ask ('copy', { form, name: n })
    if (r.error) { status (r.error, true) ; return }
    text = r.text
  })
  if (!text) return
  try { await navigator.clipboard.writeText (text) } catch { status ('the browser did not allow the clipboard', true) ; return }
  if (cut) edit ({ op: 'remove', name: n })
}

function paste (text) {
  let into = at (picked)
  while (!holds (into)) into = at (into.parent)
  edit ({ op: 'paste', name: into.name, value: text })
}
document.addEventListener ('paste', (e) => { if (designing (e)) { e.preventDefault () ; paste (e.clipboardData.getData ('text')) } })

// ---- the code ----

let lexTimer = 0
const lines = (s) => s.split ('\n').length

function gutter () {
  const n = lines ($ ('code').value)
  $ ('gutter').innerHTML = Array.from ({ length: n }, (_, i) => i + 1 === badLine ? '<span class="bad">' + (i + 1) + '</span>' : i + 1).join ('\n')
  $ ('gutter').scrollTop = $ ('code').scrollTop
}
function scroll () { $ ('paint').scrollTop = $ ('code').scrollTop ; $ ('paint').scrollLeft = $ ('code').scrollLeft ; $ ('gutter').scrollTop = $ ('code').scrollTop }

// A text field knows only one end of line.  The code is given out with the
// one its file has, and a file nobody changed exactly as it was.
const plainEnds = (s) => s.replace (/\r\n?/g, '\n')
function code () {
  const v = $ ('code').value
  if (v === plainEnds (diskCode)) return diskCode
  return diskCode.includes ('\r\n') ? v.replaceAll ('\n', '\r\n') : v
}

function setCode (text) {
  $ ('code').value = text
  retype () ; paint ()
}

// The painted lines.  What is typed shows at once: the lines that changed
// lose their colours until the lexer has answered, and the others keep them.
function lineOf (...parts) { const el = document.createElement ('span') ; el.append (...parts, '\n') ; return el }
function retype () {
  const now = $ ('code').value.split ('\n'), had = [...$ ('paint').children]
  const like = (el, l) => el !== undefined && el.textContent === l + '\n'
  let a = 0, b = 0
  while (a < now.length && like (had[a], now[a])) a++
  while (b < now.length - a && b < had.length - a && like (had[had.length - 1 - b], now[now.length - 1 - b])) b++
  for (const el of had.slice (a, had.length - b)) el.remove ()
  const next = had[had.length - b] ?? null
  for (const l of now.slice (a, now.length - b)) $ ('paint').insertBefore (lineOf (l), next)
  gutter () ; scroll ()
}

// colours from the compiler's lexer: [kind, line, column, length], 1-based
let painting = false, again = false
async function paint () {
  if (painting) { again = true ; return }
  painting = true
  try {
    do {
      again = false
      const text = $ ('code').value, r = await ask ('lex', text)
      if ($ ('code').value === text) colour (text, r)
    } while (again)
  } catch {} finally { painting = false }
}

function colour (text, r) {
  const rows = text.split ('\n').map ((l) => Array.from (l)), marks = rows.map (() => [])
  for (const [k, line, col, len] of r.tokens) {
    const cls = k === 1 ? 'err' : k === 5 || k === 6 ? 'str' : k === 3 || k === 4 ? 'num' : k >= 7 && k < 200 ? 'kw' : ''
    if (cls) marks[line - 1]?.push ([col - 1, col - 1 + len + (k === 6 ? 2 : 0), cls])      // a string's quotes are not in it
  }
  for (const c of r.comments) c.text.split ('\n').forEach ((t, i) => {
    const from = i === 0 ? c.col - 1 : 0
    marks[c.line - 1 + i]?.push ([from, from + Array.from (t).length, 'com'])
  })
  $ ('paint').replaceChildren (...rows.map ((row, i) => {
    const out = []
    let pos = 0
    for (const [a, b, cls] of marks[i].sort ((p, q) => p[0] - q[0])) {
      if (a > pos) out.push (row.slice (pos, a).join (''))
      const s = document.createElement ('span')
      s.className = cls ; s.textContent = row.slice (Math.max (a, pos), b).join ('')
      out.push (s)
      pos = Math.max (pos, b)
    }
    return lineOf (...out, row.slice (pos).join (''))
  }))
  scroll ()
}

$ ('code').addEventListener ('scroll', scroll)
$ ('code').addEventListener ('input', () => {
  badLine = 0
  retype () ; paint ()
  clearTimeout (lexTimer) ; lexTimer = setTimeout (learn, 250)
  draw ()
})
let leave = false                                 // Escape, then Tab, leaves the field
$ ('code').addEventListener ('keydown', (e) => {
  if (e.key === 'Tab' && !leave && !e.ctrlKey && !e.shiftKey) { e.preventDefault () ; document.execCommand ('insertText', false, '  ') }
  leave = e.key === 'Escape'
})

// the handlers in the code as it is; code that cannot be read now has the
// ones it had
async function learn () {
  try { const r = await ask ('handler', { code: $ ('code').value }) ; if (!r.error) knowHandlers (r.handlers) } catch {}
}

function show (which) {
  $ ('design').hidden = which !== 'form' ; $ ('codepane').hidden = which !== 'code'
  $ ('tab-form').setAttribute ('aria-selected', which === 'form')
  $ ('tab-code').setAttribute ('aria-selected', which === 'code')
  if (which === 'code') { scroll () ; $ ('code').focus () } else $ ('glass').focus ()
}

function goto (line, col) {
  show ('code')
  const t = $ ('code'), rows = t.value.split ('\n')
  let p = 0
  for (let i = 0 ; i < line - 1 && i < rows.length ; i++) p += rows[i].length + 1
  p += Math.min (Array.from (rows[line - 1] ?? '').slice (0, col - 1).join ('').length, (rows[line - 1] ?? '').length)
  t.setSelectionRange (p, p)
  t.scrollTop = Math.max (0, (line - 6) * 19.5)
  scroll ()
}

// ---- files ----

// ---- a project's forms ----

const dirtyOf = (o) => o.form !== o.diskForm || o.code !== (o.diskCode || o.newCode)

function drawForms () {
  $ ('forms').hidden = forms.length === 0
  $ ('forms').replaceChildren (...forms.map ((f) => {
    const b = document.createElement ('button')
    b.setAttribute ('role', 'tab') ; b.setAttribute ('aria-selected', f === name) ; b.dataset.form = f
    b.textContent = (others.has (f) && dirtyOf (others.get (f)) ? '• ' : '') + f
    b.onclick = () => turnTo (f)
    return b
  }), ...[['New form', 'Add a form to the project', addForm], ['Remove form', 'Take this form out of the project; its files stay', dropForm]].map (([label, title, f]) => {
    const b = document.createElement ('button') ; b.className = 'add' ; b.textContent = label ; b.title = title ; b.onclick = f ; return b
  }))
}

// what is on the screen, put away; every form keeps its own undo
function putAway () {
  if (name) others.set (name, { name, form, model, picked, diskForm, diskCode, newCode, code: code (), past, future, line: $ ('code').scrollTop })
}

function turnTo (f) {
  return inTurn (async () => {
    if (f === name) return
    let r = null
    if (!others.has (f)) {
      r = await ask ('open', {}, f)
      if (r.error) { say (r.error, 'bad') ; status ('that form cannot be opened', true) ; return }
    }
    putAway () ; choose ('') ; status ('')
    lastKey = '' ; badLine = 0 ; picks++
    if (r) { past = [] ; future = [] ; name = '' ; load (r) ; return }
    const o = others.get (f) ; others.delete (f)
    ;({ name, form, model, picked, diskForm, diskCode, newCode, past, future } = o)
    setCode (o.code) ; draw () ; drawForms () ; learn ()
    $ ('code').scrollTop = o.line ; scroll ()
  })
}

async function addForm () {
  const f = prompt ('The new form is called', '')
  if (!f) return
  let good = false
  await inTurn (async () => {
    const r = await ask ('forms', { op: 'add', form: f.trim () })
    if (r.error) { status (r.error, true) ; return }
    forms = r.forms ; good = true
  })
  if (good) turnTo (f.trim ())
}

async function dropForm () {
  const f = name
  if (!confirm ('Take ' + f + ' out of the project?  Its files stay where they are.')) return
  let next = ''
  await inTurn (async () => {
    const r = await ask ('forms', { op: 'remove', form: f })
    if (r.error) { status (r.error, true) ; return }
    forms = r.forms ; next = forms[0]
  })
  if (!next) return
  await turnTo (next)
  others.delete (f) ; drawForms ()
}

function load (r) {
  if ($ ('groups').childElementCount === 0) { classes = Object.fromEntries (r.classes.map ((c) => [c.name, c])) ; drawPalette () }
  name = r.name ; diskForm = r.diskForm ; diskCode = r.diskCode ; newCode = r.newCode
  program = r.program ; forms = r.forms ; others.delete (name)
  setCode (r.diskCode || r.newCode)
  take (r) ; drawForms () ; learn ()
}

function notice (text, ...buttons) {
  $ ('notice').replaceChildren (text, ...buttons.map (([label, f]) => {
    const b = document.createElement ('button') ; b.textContent = label ; b.onclick = () => { $ ('notice').hidden = true ; f () } ; return b
  }))
  $ ('notice').hidden = false
}

function changedOutside (what) {
  notice (what + ' was changed by another program since it was read here.',
    ['Take that version', reload], ['Keep mine and write over it', () => save (true)])
}

function reload () {
  return inTurn (async () => {
    const r = await ask ('open')
    if (r.error) { clear () ; say (r.error, 'bad') ; return }
    if (r.form !== form && form) { past.push ({ form, picked }) ; future = [] }
    const was = picked
    load (r)
    if (at (was)) pick (was)
  })
}

// coming back from another editor
window.addEventListener ('focus', () => inTurn (async () => {
  if (!name) return
  const r = await ask ('open')
  if (r.error || (r.diskForm === diskForm && r.diskCode === diskCode)) return
  if (form === diskForm && code () === diskCode) { queueMicrotask (reload) ; return }
  changedOutside ([r.diskForm !== diskForm && name + '.form', r.diskCode !== diskCode && name + 'Form.m9'].filter (Boolean).join (' and '))
}))
window.addEventListener ('beforeunload', (e) => { if (name && (form !== diskForm || code () !== diskCode) || [...others.values ()].some (dirtyOf)) e.preventDefault () })

// TRUE when the files are written, and the compiler has nothing to say
function save (force) {
  let fine = false, stuck = ''
  return inTurn (async () => {
    const mine = code (), saved = form
    status ('saving and checking')
    // the project's other forms first: the check is of them all
    for (const o of others.values ()) {
      if (!dirtyOf (o)) continue
      const r = await ask ('save', { form: o.form, code: o.code, diskForm: o.diskForm, diskCode: o.diskCode, more: 'yes' }, o.name)
      if (r.saved) { o.diskForm = o.form ; o.diskCode = o.code ; continue }
      stuck = o.name ; return
    }
    const r = await ask ('save', { form, code: mine, diskForm, diskCode, force: force ? 'yes' : '' })
    clear ()
    if (r.error) { say (r.error, 'bad') ; status ('not saved', true) ; return }
    if (r.changed) { status ('not saved', true) ; changedOutside (r.changed) ; return }
    diskForm = saved ; diskCode = mine
    for (const o of others.values ()) o.diskCode ||= o.newCode      // it has been written now
    drawForms ()
    fine = r.verdict === ''
    if (fine) say ('Saved.  The form and its code agree.', 'good') ; else report (r.verdict)
    status (fine ? 'saved' : 'saved, with mistakes', !fine)
    draw ()
  }).then (async () => {
    // it is told where it can be answered
    if (stuck) { await turnTo (stuck) ; return save (false) }
    return fine
  })
}

// ---- messages ----

function clear () { $ ('messages').replaceChildren () }
function say (text, cls = '') {
  const d = document.createElement ('div') ; d.textContent = text ; d.className = cls ; $ ('messages').append (d)
  return d
}

// what m9c says; a line about a module of the user's leads there
function report (text) {
  badLine = 0
  for (const l of text.trimEnd ().split ('\n')) {
    const m = l.match (/^(?:.*\/)?(\w+)\.m9:(\d+):(\d+): (.*)$/)
    const f = m && [name, ...forms].find ((n) => m[1] === n + 'Form')
    if (!f) { say (l, m ? 'bad' : '') ; continue }
    const d = say (''), b = document.createElement ('button')
    b.textContent = l ; b.onclick = async () => { await turnTo (f) ; goto (+m[2], +m[3]) }
    d.append (b)
    if (f === name) badLine ||= +m[2]
  }
  gutter ()
}

// ---- running ----

let watching = 0
async function run (target) {
  // The tab is opened now, by the click, or the browser would take it for
  // an advertisement.  It gets no way back to this page.
  let page = null
  if (target === 'web') { page = window.open ('/studio/wait.html', '_blank') ; if (page) page.opener = null }
  if (!await save (false)) { page?.close () ; return }
  await inTurn (() => ask ('run', target))
  const me = ++watching
  let shown = null
  for (;;) {
    let r
    try { r = await ask ('status') } catch (e) { status (e.message, true) ; return }
    if (me !== watching) return
    const over = !['building', 'running'].includes (r.state)
    if (r.log !== shown || over) {
      clear ()
      if (r.state === 'failed') report (r.log) ; else if (r.log) say (r.log)
      $ ('messages').scrollTop = $ ('messages').scrollHeight
      shown = r.log
    }
    status (r.state === 'ready' ? 'the page is built' : r.state === 'serving' ? 'the page is served by its own server'
      : r.state === 'failed' ? 'the build failed'
      : r.state.startsWith ('done') ? 'the program ended' + (r.state === 'done 0' ? '' : ' with status ' + r.state.slice (5)) : r.state, r.state === 'failed')
    if (r.state === 'ready' || r.state === 'serving') {
      // a page with a server of its own is opened at that server, which answers it
      const url = r.url || '/web/' + program + '/index.html'
      if (page && !page.closed) page.location.replace (url)
      const a = document.createElement ('a')
      a.href = url ; a.target = '_blank' ; a.rel = 'noopener' ; a.textContent = 'Open ' + url
      say ('').append (a)
    } else if (over) page?.close ()
    if (over) return
    await new Promise ((ok) => setTimeout (ok, r.state === 'building' ? 200 : 500))
  }
}

// ---- keys and buttons ----

// a key or a paste that is for the form, and not for a field
const designing = (e) => !$ ('design').hidden && !e.target.closest?.('input, select, textarea')

document.addEventListener ('keydown', (e) => {
  const ctrl = e.ctrlKey || e.metaKey, k = e.key.toLowerCase ()
  const does = (f) => { e.preventDefault () ; f () }
  if (ctrl && k === 's') return does (() => save (false))
  if (e.key === 'F9') return does (() => run (ctrl ? 'web' : 'native'))
  if (ctrl && e.key === 'F2') return does (() => $ ('stop').click ())
  if (e.key === 'F12') return does (() => show ($ ('design').hidden ? 'form' : 'code'))
  if (!designing (e) || !root ()) return
  if (ctrl && k === 'z') return does (e.shiftKey ? redo : undo)
  if (ctrl && k === 'y') return does (redo)
  if (ctrl && (k === 'c' || k === 'x') && !String (getSelection ())) return does (() => copy (k === 'x'))
  const c = at (picked)
  if ((e.key === 'Delete' || e.key === 'Backspace') && c !== root ()) return does (() => edit ({ op: 'remove', name: picked }))
  if (e.key === 'Escape') return does (() => {
    if (drag) { drag = null ; marks () } else if (placing) choose ('') ; else if (c !== root ()) pick (c.parent)
  })
  if (e.key === 'Enter' && e.target === $ ('glass')) return does (() => activate (picked))
  const step = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[e.key]
  if (step && (ctrl || e.shiftKey)) return does (() => inTurn (async () => {}).then (() => {
    const n = at (picked)
    const to = e.shiftKey ? { x: n.x, y: n.y, w: Math.max (1, n.w + step[0]), h: Math.max (1, n.h + step[1]) }
      : { x: n.x + step[0], y: n.y + step[1], w: n.w, h: n.h }
    if (e.shiftKey || n !== root ()) edit ({ op: 'bounds', name: n.name, ...to }, 'keys ' + n.name)
  }))
})

$ ('save').onclick = () => save (false)
$ ('undo').onclick = undo
$ ('redo').onclick = redo
$ ('run').onclick = () => run ('native')
$ ('runweb').onclick = () => run ('web')
$ ('stop').onclick = () => inTurn (() => ask ('run', 'stop'))
$ ('earlier').onclick = () => edit ({ op: 'order', name: picked, by: -1 })
$ ('later').onclick = () => edit ({ op: 'order', name: picked, by: 1 })
$ ('remove').onclick = () => edit ({ op: 'remove', name: picked })
$ ('tab-form').onclick = () => show ('form')
$ ('tab-code').onclick = () => show ('code')
for (const t of ['props', 'events']) $ ('tab-' + t).onclick = () => {
  tab = t
  for (const u of ['props', 'events']) $ ('tab-' + u).setAttribute ('aria-selected', u === t)
  drawProps ()
}

reload ()
