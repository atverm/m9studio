// bootcss.mjs PAGE BOOTSTRAP.CSS holds a Bootstrap form's page (PAGE, the
// folder build-web.sh made of test/boot/Boot.form) to Bootstrap itself
// (docs/style-plan.md, gate 1): a page of Bootstrap's own markup with its
// CSS (tools/bootstrap.sh) is drawn in the same Chromium, light and dark
// (data-bs-theme, and prefers-color-scheme for ours), and the computed
// colours, radii and shadows are compared, element by element and state
// by state:
//   body       its background and text
//   card       the edge and its radius, the header's ground and line
//   field      .form-control: border, radius, ground, text; focused: the
//              border and the ring
//   buttons    every variant, filled and outlined, at rest, under the
//              mouse and pressed: ground, border, text; the radius; the
//              link's underline; a disabled one's opacity
//   tabs       .nav-tabs: the active tab's text, ground and border, an
//              inactive one's at rest and under the mouse, the line under
//              them, the radius
//   progress   .progress: the track's ground and radius, the bar's ground
//   alerts     .alert-*, every variant: text, ground, border, radius
//   badges     .text-bg-* .badge, every variant: ground, text, weight, radius
//   navbar     .navbar.bg-body-tertiary: its ground; a .nav-link at rest,
//              under the mouse and active
//   checks     .form-check-input, a box and a circle, off and on: ground,
//              border, the radius against the width
//   size       -sm and -lg of a button and a field: the radius, and the
//              text's size against the normal one's
// Bootstrap's translucent colours are flattened over its body, as ours
// are written; its transitions are turned off, so a state is read at its
// end.  Exact, but within 1 of 255 a channel where a colour was flattened;
// alpha within 0.01.  It prints the
// count of comparisons, and each that differs, and exits 1 if one does.
import http from 'node:http'
import fs from 'node:fs'
import path from 'node:path'
import { createRequire } from 'node:module'
const { chromium } = createRequire (import.meta.url) (process.env.PLAYWRIGHT || 'playwright')

const [dir, css] = process.argv.slice (2)
const Variants = ['primary', 'secondary', 'success', 'danger', 'warning', 'info', 'light', 'dark', 'link']
const Shades = Variants.filter ((v) => v !== 'link')
const types = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.wasm': 'application/wasm' }
const oracle = (theme) => `<!DOCTYPE html><html data-bs-theme="${theme}"><head><link rel="stylesheet" href="/bs.css"><style>* { transition: none !important }</style></head>
<body style="padding: 20px"><div class="card" id="card" style="width: 300px"><div class="card-header" id="head">Header</div>
<div class="card-body">body</div></div><p><input class="form-control" id="field" style="width: 200px"></p><p>
${Variants.map ((v) => `<button class="btn btn-${v}" id="b-${v}">${v}</button>`).join ('\n')}</p><p>
${Variants.filter ((v) => v !== 'link').map ((v) => `<button class="btn btn-outline-${v}" id="o-${v}">${v}</button>`).join ('\n')}</p>
<p><button class="btn btn-primary" id="off" disabled>off</button></p>
<ul class="nav nav-tabs" id="tabs"><li class="nav-item"><button class="nav-link active" id="t-on">First</button></li>
<li class="nav-item"><button class="nav-link" id="t-off">Second</button></li></ul>
<div class="progress" id="prog" style="margin-top: 20px"><div class="progress-bar" id="pbar" style="width: 40%"></div></div>
${Shades.map ((v) => `<div class="alert alert-${v}" id="a-${v}">${v}</div><span class="badge text-bg-${v}" id="g-${v}">${v}</span>`).join ('\n')}
<nav class="navbar bg-body-tertiary" id="nav"><div class="navbar-nav flex-row gap-3"><a class="nav-link active" href="#" id="n-on">Home</a>
<a class="nav-link" href="#" id="n-off">Orders</a></div></nav>
<p><input class="form-check-input" type="checkbox" id="k-off"> <input class="form-check-input" type="checkbox" id="k-on" checked>
<input class="form-check-input" type="radio" id="r-off" name="r"> <input class="form-check-input" type="radio" id="r-on" name="r2" checked></p>
<p><button class="btn btn-primary btn-sm" id="b-sm">sm</button> <button class="btn btn-primary btn-lg" id="b-lg">lg</button>
<input class="form-control form-control-sm" id="f-sm"><input class="form-control form-control-lg" id="f-lg"></p>
</body></html>`
const server = http.createServer ((q, r) => {
  const u = q.url.split ('?')[0]
  if (u === '/bs.css') { r.writeHead (200, { 'content-type': 'text/css' }) ; r.end (fs.readFileSync (css)) ; return }
  if (u.startsWith ('/oracle-')) { r.writeHead (200, { 'content-type': 'text/html' }) ; r.end (oracle (u.slice (8))) ; return }
  const f = path.join (dir, path.basename (u) || 'index.html')
  if (!fs.existsSync (f)) { r.writeHead (404) ; r.end () ; return }
  r.writeHead (200, { 'content-type': types[path.extname (f)] || 'application/octet-stream' }) ; r.end (fs.readFileSync (f))
})
await new Promise ((ok) => server.listen (0, '127.0.0.1', ok))
const base = `http://127.0.0.1:${server.address ().port}`

const rgba = (s) => {
  const m = /rgba?\(([^)]+)\)/.exec (s) ; if (!m) return null
  const p = m[1].split (/[ ,/]+/).filter (Boolean).map (Number)
  return [p[0], p[1], p[2], p.length > 3 ? p[3] : 1]
}
const over = (c, under) => c[3] >= 1 ? c : [0, 1, 2].map ((i) => Math.round (c[i] * c[3] + under[i] * (1 - c[3]))).concat ([1])
const ring = (s) => ({ color: rgba (s), spread: Number ((/(-?[\d.]+)px(?: inset)?\s*$/.exec (s) || [0, -1])[1]) })

let compared = 0
const differs = []
// exactly, but within 1 a channel where Bootstrap's colour was flattened
const same = (what, want, got, tol = 0) => {
  compared++
  if (want === null || got === null) { differs.push (`${what}: ${JSON.stringify (want)} where ${JSON.stringify (got)}`) ; return }
  if (want[3] === 0 && got[3] === 0) return
  const off = [0, 1, 2].some ((i) => Math.abs (want[i] - got[i]) > tol) || Math.abs (want[3] - got[3]) > 0.01
  if (off) differs.push (`${what}: Bootstrap rgba(${want.join (', ')}), ours rgba(${got.join (', ')})`)
}
const equal = (what, want, got) => { compared++ ; if (want !== got) differs.push (`${what}: Bootstrap ${want}, ours ${got}`) }

const style = (page, sel, props) => page.locator (sel).first ().evaluate ((el, props) => {
  const cs = getComputedStyle (el) ; return Object.fromEntries (props.map ((p) => [p, cs[p]]))
}, props)
const Props = ['backgroundColor', 'borderTopColor', 'color']
// each state of a button: at rest, under the mouse, pressed
async function states (page, sel) {
  const out = {}
  await page.mouse.move (0, 0) ; out.rest = await style (page, sel, [...Props, 'borderTopLeftRadius', 'textDecorationLine', 'opacity'])
  await page.hover (sel) ; out.hover = await style (page, sel, Props)
  await page.mouse.down () ; out.active = await style (page, sel, Props) ; await page.mouse.up ()
  await page.mouse.move (0, 0)
  return out
}

const browser = await chromium.launch ()
try {
  for (const theme of ['light', 'dark']) {
    const page = await browser.newPage ({ viewport: { width: 900, height: 680 }, colorScheme: theme })
    page.setDefaultTimeout (10000)
    // ---- Bootstrap's ----
    await page.goto (`${base}/oracle-${theme}`)
    const B = {}
    B.body = await style (page, 'body', ['backgroundColor', 'color'])
    const bodyBg = rgba (B.body.backgroundColor)
    B.card = await style (page, '#card', ['backgroundColor', 'borderTopColor', 'borderTopLeftRadius'])
    B.head = await style (page, '#head', ['backgroundColor', 'borderBottomColor'])
    B.field = await style (page, '#field', ['backgroundColor', 'borderTopColor', 'borderTopLeftRadius', 'color'])
    await page.focus ('#field') ; B.focus = await style (page, '#field', ['borderTopColor', 'boxShadow']) ; await page.locator ('#field').blur ()
    B.buttons = {}
    for (const v of Variants) B.buttons[v] = await states (page, `#b-${v}`)
    for (const v of Variants.filter ((v) => v !== 'link')) B.buttons['outline-' + v] = await states (page, `#o-${v}`)
    B.off = await style (page, '#off', ['opacity'])
    // the focus ring of a button the keyboard reached: filled, and outlined
    const ringOf = async (sel) => { await page.keyboard.press ('Shift') ; await page.focus (sel) ; const r = await style (page, sel, ['boxShadow']) ; await page.locator (sel).blur () ; return r }
    B.ring = { filled: await ringOf ('#b-primary'), outlined: await ringOf ('#o-secondary') }
    const Tab = ['color', 'backgroundColor', 'borderTopColor', 'borderBottomColor', 'borderTopLeftRadius']
    B.tabOn = await style (page, '#t-on', Tab)
    await page.mouse.move (0, 0) ; B.tabOff = await style (page, '#t-off', Tab)
    await page.hover ('#t-off') ; B.tabHover = await style (page, '#t-off', Tab) ; await page.mouse.move (0, 0)
    B.tabLine = await style (page, '#tabs', ['borderBottomColor'])
    B.prog = await style (page, '#prog', ['backgroundColor', 'borderTopLeftRadius'])
    B.bar = await style (page, '#pbar', ['backgroundColor'])
    const Alert = ['color', 'backgroundColor', 'borderTopColor', 'borderTopLeftRadius'], Badge = ['backgroundColor', 'color', 'fontWeight', 'borderTopLeftRadius']
    B.alerts = {} ; B.badges = {}
    for (const v of Shades) { B.alerts[v] = await style (page, `#a-${v}`, Alert) ; B.badges[v] = await style (page, `#g-${v}`, Badge) }
    B.nav = await style (page, '#nav', ['backgroundColor'])
    await page.mouse.move (0, 0) ; B.navOff = await style (page, '#n-off', ['color'])
    await page.hover ('#n-off') ; B.navHover = await style (page, '#n-off', ['color']) ; await page.mouse.move (0, 0)
    B.navOn = await style (page, '#n-on', ['color'])
    const Check = ['backgroundColor', 'borderTopColor', 'borderTopLeftRadius', 'width']
    B.checks = {}
    for (const k of ['k-off', 'k-on', 'r-off', 'r-on']) B.checks[k] = await style (page, '#' + k, Check)
    const Sized = ['borderTopLeftRadius', 'fontSize']
    B.size = {}
    for (const k of ['b-primary', 'b-sm', 'b-lg', 'field', 'f-sm', 'f-lg']) B.size[k] = await style (page, '#' + k, Sized)
    // ---- ours: Boot's page, each variant a copy of its Save button ----
    await page.goto (`${base}/index.html`)
    await page.waitForFunction (() => document.querySelector ('.m9-bootstrap .m9-client .m9-button'))
    await page.evaluate ((Variants) => {
      const save = [...document.querySelectorAll ('.m9-button')].find ((b) => b.textContent === 'Save')
      const client = document.querySelector ('.m9-main > .m9-client')
      const put = (id, v, outline, i) => {
        const b = save.cloneNode (true) ; b.id = id ; b.dataset.variant = v ; b.classList.toggle ('m9-outline', outline)
        // right of the form (360 wide), where nothing of Boot's stands
        Object.assign (b.style, { left: 400 + (i % 6) * 70 + 'px', top: 20 + Math.floor (i / 6) * 40 + 'px', width: '64px', height: '30px' })
        client.append (b) ; return b
      }
      let i = 0
      for (const v of Variants) put ('b-' + v, v, false, i++)
      for (const v of Variants.filter ((v) => v !== 'link')) put ('o-' + v, v, true, i++)
      put ('off', 'primary', false, i++).disabled = true
      // each variant of the alert and the badge, copies of Boot's own
      for (const [id, v] of [['b-sm', 'small'], ['b-lg', 'large']]) { const b = put (id, 'primary', false, i++) ; b.dataset.size = v }
      const edit = document.querySelector ('.m9-edit')
      for (const [id, v, k] of [['f-sm', 'small', 0], ['f-lg', 'large', 1]]) {
        const e = edit.cloneNode (true) ; e.id = id ; e.dataset.size = v ; e.style.left = '400px' ; e.style.top = 180 + 40 * k + 'px' ; client.append (e)
      }
      // each state of the check box and the radio button, copies of Boot's
      for (const [id, kind, on, k] of [['k-off', '.m9-checkbox', false, 0], ['k-on', '.m9-checkbox', true, 1], ['r-off', '.m9-radiobutton', false, 2], ['r-on', '.m9-radiobutton', true, 3]]) {
        const c = document.querySelector (kind).cloneNode (true) ; c.querySelector ('input').id = id ; c.querySelector ('input').checked = on
        c.querySelector ('input').name = id ; c.style.left = '520px' ; c.style.top = 180 + 24 * k + 'px' ; client.append (c)
      }
      const alert = document.querySelector ('.m9-alert'), badge = document.querySelector ('.m9-badge')
      Variants.filter ((v) => v !== 'link').forEach ((v, k) => {
        const a = alert.cloneNode (true) ; a.id = 'a-' + v ; a.dataset.variant = v ; a.style.left = '400px' ; a.style.top = 270 + 44 * k + 'px' ; client.append (a)
        const g = badge.cloneNode (true) ; g.id = 'g-' + v ; g.dataset.variant = v ; g.style.top = 270 + 44 * k + 'px' ; g.style.left = '760px' ; client.append (g)
      })
    }, Variants)
    const O = {}
    O.body = await style (page, '.m9-main > .m9-client', ['backgroundColor', 'color'])
    O.card = await style (page, '.m9-card', ['backgroundColor', 'boxShadow', 'borderTopLeftRadius'])
    O.head = await style (page, '.m9-card-header', ['backgroundColor', 'borderBottomColor'])
    await page.evaluate (() => document.activeElement?.blur ())      // the first field had the keyboard
    O.field = await style (page, '.m9-edit', ['backgroundColor', 'borderTopColor', 'borderTopLeftRadius', 'color'])
    await page.focus ('.m9-edit') ; O.focus = await style (page, '.m9-edit', ['borderTopColor', 'boxShadow']) ; await page.locator ('.m9-edit').first ().blur ()
    O.buttons = {}
    for (const v of Variants) O.buttons[v] = await states (page, `#b-${v}`)
    for (const v of Variants.filter ((v) => v !== 'link')) O.buttons['outline-' + v] = await states (page, `#o-${v}`)
    O.off = await style (page, '#off', ['opacity'])
    O.ring = { filled: await ringOf ('#b-primary'), outlined: await ringOf ('#o-secondary') }
    O.tabOn = await style (page, '.m9-tab[aria-selected=true]', Tab)
    await page.mouse.move (0, 0) ; O.tabOff = await style (page, '.m9-tab[aria-selected=false]', Tab)
    await page.hover ('.m9-tab[aria-selected=false]') ; O.tabHover = await style (page, '.m9-tab[aria-selected=false]', Tab) ; await page.mouse.move (0, 0)
    O.tabLine = await style (page, '.m9-pagecontrol > .m9-inside', ['borderTopColor'])
    O.prog = await style (page, '.m9-progressbar', ['backgroundColor', 'borderTopLeftRadius'])
    O.bar = await style (page, '.m9-progressbar > div', ['backgroundColor'])
    O.alerts = {} ; O.badges = {}
    for (const v of Shades) { O.alerts[v] = await style (page, `#a-${v}`, Alert) ; O.badges[v] = await style (page, `#g-${v}`, Badge) }
    O.nav = await style (page, '.m9-toolbar', ['backgroundColor'])
    await page.mouse.move (0, 0) ; O.navOff = await style (page, '.m9-toolbutton:not([aria-pressed=true])', ['color'])
    await page.hover ('.m9-toolbutton:not([aria-pressed=true])') ; O.navHover = await style (page, '.m9-toolbutton:not([aria-pressed=true])', ['color']) ; await page.mouse.move (0, 0)
    O.navOn = await style (page, '.m9-toolbutton[aria-pressed=true]', ['color'])
    O.checks = {}
    for (const k of ['k-off', 'k-on', 'r-off', 'r-on']) O.checks[k] = await style (page, '#' + k, Check)
    O.size = {}
    for (const [k, sel] of [['b-primary', '#b-primary'], ['b-sm', '#b-sm'], ['b-lg', '#b-lg'], ['field', '.m9-edit'], ['f-sm', '#f-sm'], ['f-lg', '#f-lg']]) O.size[k] = await style (page, sel, Sized)
    await page.close ()

    // ---- the comparisons ----
    const t = (s) => `${theme}: ${s}`
    same (t ('body ground'), rgba (B.body.backgroundColor), rgba (O.body.backgroundColor))
    same (t ('body text'), rgba (B.body.color), rgba (O.body.color))
    const cardBg = rgba (B.card.backgroundColor)[3] ? over (rgba (B.card.backgroundColor), bodyBg) : bodyBg
    same (t ('card ground'), cardBg, rgba (O.card.backgroundColor), 1)
    same (t ('card edge'), over (rgba (B.card.borderTopColor), cardBg), ring (O.card.boxShadow).color, 1)
    equal (t ('card radius'), B.card.borderTopLeftRadius, O.card.borderTopLeftRadius)
    same (t ('header ground'), over (rgba (B.head.backgroundColor), cardBg), rgba (O.head.backgroundColor), 1)
    same (t ('header line'), over (rgba (B.head.borderBottomColor), cardBg), rgba (O.head.borderBottomColor), 1)
    for (const p of ['backgroundColor', 'borderTopColor', 'color']) same (t ('field ' + p), over (rgba (B.field[p]), bodyBg), rgba (O.field[p]), 1)
    equal (t ('field radius'), B.field.borderTopLeftRadius, O.field.borderTopLeftRadius)
    same (t ('focused field border'), rgba (B.focus.borderTopColor), rgba (O.focus.borderTopColor))
    same (t ('focus ring'), ring (B.focus.boxShadow).color, ring (O.focus.boxShadow).color)
    equal (t ('focus ring width'), ring (B.focus.boxShadow).spread, ring (O.focus.boxShadow).spread)
    for (const k of Object.keys (B.buttons)) {
      for (const st of ['rest', 'hover', 'active']) {
        for (const p of Props) same (t (`${k} ${st} ${p}`), rgba (B.buttons[k][st][p]), rgba (O.buttons[k][st][p]))
      }
      equal (t (`${k} radius`), B.buttons[k].rest.borderTopLeftRadius, O.buttons[k].rest.borderTopLeftRadius)
      equal (t (`${k} underline`), B.buttons[k].rest.textDecorationLine, O.buttons[k].rest.textDecorationLine)
    }
    equal (t ('disabled opacity'), B.off.opacity, O.off.opacity)
    for (const k of ['filled', 'outlined']) {
      same (t (`${k} button's focus ring`), ring (B.ring[k].boxShadow).color, ring (O.ring[k].boxShadow).color)
      equal (t (`${k} button's focus ring width`), ring (B.ring[k].boxShadow).spread, ring (O.ring[k].boxShadow).spread)
    }
    for (const [k, b, o] of [['active tab', B.tabOn, O.tabOn], ['inactive tab', B.tabOff, O.tabOff], ['tab under the mouse', B.tabHover, O.tabHover]]) {
      for (const p of ['color', 'backgroundColor', 'borderTopColor', 'borderBottomColor']) same (t (`${k} ${p}`), rgba (b[p]), rgba (o[p]))
      equal (t (`${k} radius`), b.borderTopLeftRadius, o.borderTopLeftRadius)
    }
    same (t ('the line under the tabs'), rgba (B.tabLine.borderBottomColor), rgba (O.tabLine.borderTopColor))
    same (t ('progress track'), rgba (B.prog.backgroundColor), rgba (O.prog.backgroundColor))
    equal (t ('progress radius'), B.prog.borderTopLeftRadius, O.prog.borderTopLeftRadius)
    same (t ('progress bar'), rgba (B.bar.backgroundColor), rgba (O.bar.backgroundColor))
    same (t ('navbar ground'), rgba (B.nav.backgroundColor), rgba (O.nav.backgroundColor))
    same (t ('nav link'), rgba (B.navOff.color), rgba (O.navOff.color))
    same (t ('nav link under the mouse'), rgba (B.navHover.color), rgba (O.navHover.color))
    same (t ('active nav link'), rgba (B.navOn.color), rgba (O.navOn.color))
    const px = (s) => parseFloat (s)
    // a radius as a part of the width: '50%' is .5; Bootstrap's .25em is .25 at any size
    const part = (r, w) => r.endsWith ('%') ? (parseFloat (r) / 100).toFixed (2) : (px (r) / px (w)).toFixed (2)
    for (const k of ['k-off', 'k-on', 'r-off', 'r-on']) {
      same (t (`${k} ground`), over (rgba (B.checks[k].backgroundColor), bodyBg), rgba (O.checks[k].backgroundColor), 1)
      same (t (`${k} border`), rgba (B.checks[k].borderTopColor), rgba (O.checks[k].borderTopColor))
      equal (t (`${k} radius against the width`), part (B.checks[k].borderTopLeftRadius, B.checks[k].width), part (O.checks[k].borderTopLeftRadius, O.checks[k].width))
    }
    for (const [k, base] of [['b-sm', 'b-primary'], ['b-lg', 'b-primary'], ['f-sm', 'field'], ['f-lg', 'field']]) {
      equal (t (`${k} radius`), B.size[k].borderTopLeftRadius, O.size[k].borderTopLeftRadius)
      equal (t (`${k} text against the normal`), (px (B.size[k].fontSize) / px (B.size[base].fontSize)).toFixed (3), (px (O.size[k].fontSize) / px (O.size[base].fontSize)).toFixed (3))
    }
    for (const v of Shades) {
      for (const p of ['color', 'backgroundColor', 'borderTopColor']) same (t (`alert ${v} ${p}`), rgba (B.alerts[v][p]), rgba (O.alerts[v][p]))
      equal (t (`alert ${v} radius`), B.alerts[v].borderTopLeftRadius, O.alerts[v].borderTopLeftRadius)
      for (const p of ['backgroundColor', 'color']) same (t (`badge ${v} ${p}`), rgba (B.badges[v][p]), rgba (O.badges[v][p]))
      equal (t (`badge ${v} weight`), B.badges[v].fontWeight, O.badges[v].fontWeight)
      equal (t (`badge ${v} radius`), B.badges[v].borderTopLeftRadius, O.badges[v].borderTopLeftRadius)
    }
  }
} finally { await browser.close () ; server.close () }
for (const d of differs) console.log ('bootcss: differs: ' + d)
console.log (`bootcss: ${compared} values compared with Bootstrap's own page, light and dark; ${differs.length} differ`)
process.exit (differs.length ? 1 : 0)
