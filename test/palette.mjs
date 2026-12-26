// palette.mjs URL DIR puts one of every control the palette has into
// DIR/Many.form, with the mouse, sets a property of each kind, and holds
// the program in the browser to what was drawn.  stage2.sh starts it.
// SHOTS=FOLDER keeps pictures.
import fs from 'node:fs'
import { createRequire } from 'node:module'
const { chromium } = createRequire (import.meta.url) (process.env.PLAYWRIGHT || 'playwright')

const [url, dir] = process.argv.slice (2)
const need = (ok, what) => { if (!ok) throw new Error (what) }
const same = (got, want, what) => need (got === want, what + '\n--- wanted\n' + want + '\n--- got\n' + got)
const browser = await chromium.launch ()
const context = await browser.newContext ({ viewport: { width: 1280, height: 960 }, deviceScaleFactor: process.env.SHOTS ? 2 : 1 })
const page = await context.newPage ()
page.setDefaultTimeout (8000)
const errors = []
page.on ('pageerror', (e) => errors.push (e.message))
const shot = async (p, n) => { if (process.env.SHOTS) await p.screenshot ({ path: process.env.SHOTS + '/' + n + '.png' }) }
const status = () => page.locator ('#status').innerText ()
async function until (f, what, limit = 8000) {
  for (const end = Date.now () + limit ; ;) {
    if (await f ()) return
    if (Date.now () > end) throw new Error ('waited in vain: ' + what + '\nstatus: ' + await status () + '\n' + await page.locator ('#messages').innerText ())
    await page.waitForTimeout (30)
  }
}
const names = () => page.locator ('#tree button').evaluateAll ((l) => l.map ((b) => b.dataset.name))
const field = (p) => page.locator ('[data-row="' + p + '"]').locator ('input:not([type=color]), select, textarea').first ()
const propIs = (p, want) => until (async () => await field (p).inputValue () === want, p + ' = ' + want)
async function set (p, value) {
  if (await field (p).evaluate ((f) => f.tagName) === 'SELECT') await field (p).selectOption (value)
  else { await field (p).fill (value) ; await field (p).press ('Control+Enter') }
  await propIs (p, value)
}
// as a hand does: the button is down for a while
async function choose (n) { await page.locator ('#tree [data-name=' + n + ']').click ({ delay: 80 }) ; await propIs ('Name', n) }
const put = new Set ()
// one more control of `cls': its button in the palette, then what `place' does
async function adds (cls, place = async () => {}) {
  const b = page.locator ('#palette [data-class=' + cls + ']'), before = await names ()
  await page.locator ('#groups [data-group="' + await b.getAttribute ('data-group') + '"]').click ()
  await b.click () ; await place ()
  await until (async () => (await names ()).length === before.length + 1, 'a ' + cls)
  put.add (cls)
  need ((await names ()).includes (cls + '1'), 'it is named ' + cls + '1')
}
// draws one in the glass
const draws = (cls, x, y, w, h) => adds (cls, async () => {
  const b = await page.locator ('#glass').boundingBox ()
  await page.mouse.move (b.x + x, b.y + y) ; await page.mouse.down ()
  await page.mouse.move (b.x + x + w, b.y + y + h, { steps: 3 }) ; await page.mouse.up ()
})
// the form file's lines for one control, up to what is in it
const written = (n) => fs.readFileSync (dir + '/Many.form', 'utf8').split (new RegExp ('^ *\\w+ ' + n + '$', 'm'))[1] ?? ''

try {
  await page.goto (url)
  await until (async () => (await names ()).join () === 'Many', 'an empty form')
  await set ('Caption', 'M9 many') ; await set ('ClientWidth', '640') ; await set ('ClientHeight', '480')

  await draws ('Label', 8, 8, 120, 24) ; await draws ('Edit', 8, 40, 120, 24) ; await draws ('Button', 136, 40, 80, 24)
  await draws ('Memo', 8, 72, 120, 56) ; await draws ('CheckBox', 136, 72, 88, 24) ; await draws ('RadioButton', 136, 104, 104, 24)
  await draws ('RadioGroup', 248, 8, 104, 80) ; await draws ('ComboBox', 8, 136, 120, 24) ; await draws ('ListBox', 136, 136, 104, 56)
  await draws ('SpinEdit', 8, 168, 56, 24) ; await draws ('DateEdit', 8, 200, 120, 24) ; await draws ('ProgressBar', 136, 200, 104, 16)
  await draws ('TrackBar', 8, 232, 120, 32) ; await draws ('Image', 248, 96, 48, 48) ; await draws ('Surface', 304, 96, 48, 48)
  await draws ('StringGrid', 8, 272, 232, 88) ; await draws ('TreeView', 248, 152, 104, 88)
  await draws ('CodeEdit', 136, 228, 104, 36) ; await draws ('PaintBox', 248, 248, 104, 40) ; await draws ('Chart', 8, 368, 168, 104)
  await draws ('MapChart', 184, 368, 84, 104) ; await draws ('PlotChart', 272, 368, 80, 104) ; await draws ('Card', 248, 296, 104, 64)
  await draws ('Panel', 368, 8, 264, 464) ; await set ('Align', 'Right') ; await propIs ('Left', '376')
  await draws ('GroupBox', 384, 16, 240, 80) ; await set ('Align', 'Top')
  await draws ('Splitter', 384, 120, 240, 8) ; await set ('Align', 'Top')
  await draws ('PageControl', 384, 160, 240, 200) ; await set ('Align', 'Client')
  await adds ('TabSheet')
  await draws ('ScrollBox', 400, 200, 160, 120)
  await draws ('Alert', 392, 330, 200, 24) ; await draws ('Badge', 72, 168, 56, 20)
  // each stands in what was under the mouse, or was chosen
  const depth = await page.locator ('#tree button').evaluateAll ((l) => Object.fromEntries (l.map ((b) => [b.dataset.name, parseInt (b.style.paddingLeft)])))
  same ([depth.Panel1, depth.GroupBox1, depth.Splitter1, depth.PageControl1, depth.TabSheet1, depth.ScrollBox1].join (' '), '24 40 40 40 56 72', 'the containers hold each other')

  // ---- the rest has its place in the tray ----
  await choose ('Many')
  await adds ('MainMenu') ; await adds ('MenuItem') ; await set ('Caption', 'File')
  await page.locator ('#window .m9-bar').getByText ('File').click () ; await propIs ('Name', 'MenuItem1')
  await adds ('ActionList') ; await adds ('Action') ; await set ('ShortCut', 'Ctrl+K')
  await adds ('PopupMenu') ; await adds ('Timer') ; await adds ('OpenDialog') ; await adds ('SaveDialog')
  await adds ('SelectDirectoryDialog') ; await adds ('Process')
  same ((await page.locator ('#tray button').evaluateAll ((l) => l.map ((b) => b.dataset.name))).join (' '),
    'MainMenu1 ActionList1 PopupMenu1 Timer1 OpenDialog1 SaveDialog1 SelectDirectoryDialog1 Process1', 'the tray')
  // the bars go to their edges by themselves, and what stood there makes room
  await choose ('Many') ; await draws ('ToolBar', 8, 0, 120, 7) ; await propIs ('Align', 'Top')
  await adds ('ToolButton') ; await set ('Caption', 'Go')
  await choose ('Many') ; await draws ('StatusBar', 8, 473, 120, 6) ; await propIs ('Align', 'Bottom') ; await set ('SimpleText', 'ready')
  await page.locator ('#tray [data-name=Timer1]').click () ; await propIs ('Interval', '1000')
  const all = await page.locator ('#palette [data-class]').evaluateAll ((l) => l.map ((b) => b.dataset.class))
  same (all.filter ((c) => !put.has (c)).join (' '), '', 'the palette has nothing else')

  // ---- the inspector has a way for each kind of value ----
  await choose ('RadioGroup1') ; await set ('Items', 'one\ntwo') ; await set ('ItemIndex', '1')
  await choose ('ListBox1') ; await set ('Items', "a\nit's b")
  await choose ('TreeView1') ; await set ('Items', 'top\n  under')
  await choose ('ComboBox1') ; await set ('Style', 'DropDownList')
  await choose ('CheckBox1') ; await set ('Checked', 'TRUE')
  await choose ('Label1') ; await set ('Font.Color', '#a02020') ; await page.locator ('[data-row="Font.Style"]').getByLabel ('Bold').check ()
  await choose ('Image1') ; await set ('Picture', 'check.png')
  await until (() => page.locator ('#surface img').evaluate ((i) => i.naturalWidth > 0), 'the picture is shown')
  await choose ('StringGrid1') ; await set ('ColCount', '3') ; await set ('ColWidths', '[40, 100, 60]')
  await choose ('Button1') ; await set ('Action', 'Action1')
  await choose ('CodeEdit1') ; await set ('Lines', 'MODULE M ;\nEND M.')
  // typed, and left by a click on another: the value is set, the click heard
  await choose ('Edit1') ; await field ('Text').fill ('typed') ; await choose ('CheckBox1') ; await choose ('Edit1') ; await propIs ('Text', 'typed')
  // and it is heard when the answer comes only after it
  await page.route ('**/api/edit', async (r) => { await new Promise ((ok) => setTimeout (ok, 250)) ; await r.continue () })
  await field ('Text').fill ('slow') ; await choose ('CheckBox1') ; await page.waitForTimeout (400)
  await propIs ('Name', 'CheckBox1') ; await page.unroute ('**/api/edit')
  await choose ('Edit1') ; await propIs ('Text', 'slow')
  await choose ('PageControl1') ; await adds ('TabSheet')
  const tab = await page.locator ('#surface .m9-tab').first ().boundingBox ()
  await page.mouse.click (tab.x + 8, tab.y + 8) ; await propIs ('Name', 'TabSheet1')
  need (await page.locator ('#surface [data-control=ScrollBox1]').isVisible (), 'a click on its tab shows the page')
  await choose ('MenuItem1') ; await page.click ('#tab-events')
  await page.getByLabel ('OnClick: go to the handler').click ()
  await until (async () => (await page.locator ('#code').inputValue ()).includes ('END MenuItem1Click ;'), 'a handler for the menu')
  await shot (page, 'palette')
  await page.keyboard.press ('Control+s') ; await until (async () => await status () === 'saved', 'saved, and no mistakes', 30000)
  need (written ('RadioGroup1').includes ("Items = ['one', 'two']") && written ('ListBox1').includes ('"it\'s b"')
    && written ('StringGrid1').includes ('ColWidths = [40, 100, 60]') && written ('Label1').includes ('Font.Style = [Bold]')
    && written ('Button1').includes ('Action = Action1'), 'the form file has the values')

  // ---- and it runs as it was drawn ----
  await page.keyboard.press ('F12')
  const looks = (p, frame) => p.locator (frame + ' [data-control]').evaluateAll ((l, frame) => l.filter ((e) => e.offsetParent).map ((e) => {
    const f = document.querySelector (frame), o = f.getBoundingClientRect (), r = e.getBoundingClientRect ()
    return [e.className, r.x - o.x - f.clientLeft, r.y - o.y - f.clientTop, r.width, r.height, getComputedStyle (e).font].join (' ')
  }).join ('\n'), frame)
  const surface = await looks (page, '#surface')
  const opened = context.waitForEvent ('page')
  await page.keyboard.press ('Control+F9')
  const web = await opened, wrong = []
  web.on ('pageerror', (e) => wrong.push (e.message))
  await web.waitForURL ('**/web/Many/index.html', { timeout: 60000 })
  await web.locator ('.m9-client .m9-button').first ().waitFor () ; await web.waitForTimeout (200)
  // the program fills its page: at the form's size, the menu bar above, it is as drawn
  const [fw, fh] = await web.locator ('.m9-main').evaluate ((el) => [Number (el.dataset.width), Number (el.dataset.height)])
  const bar = await web.locator ('.m9-main > .m9-bar').evaluate ((el) => Math.ceil (el.getBoundingClientRect ().height))
  await web.setViewportSize ({ width: fw, height: fh + bar }) ; await web.waitForTimeout (300)
  same (await looks (web, '.m9-client'), surface, 'the program looks as it was drawn')
  await shot (web, 'palette-web')
  need (errors.length + wrong.length === 0, 'errors in the pages: ' + errors + wrong)
  console.log ('palette: ' + put.size + ' kinds of control, drawn, set and run')
} catch (e) {
  console.error ('palette: FAIL: ' + e.message + '\n' + errors.join ('\n'))
  await shot (page, 'palette-fail')
  process.exitCode = 1
} finally { await browser.close () }
