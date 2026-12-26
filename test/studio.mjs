// studio.mjs URL DIR CLOSEWIN drives the designer that stage2.sh started
// for DIR/Greet.form, as a person does: with a mouse and a keyboard.
// stage2.sh says what it holds.  SHOTS=FOLDER keeps pictures.
import fs from 'node:fs'
import { execFileSync } from 'node:child_process'
import { createRequire } from 'node:module'
const { chromium } = createRequire (import.meta.url) (process.env.PLAYWRIGHT || 'playwright')

const [url, dir, closewin] = process.argv.slice (2)
const read = (f) => fs.readFileSync (dir + '/' + f, 'utf8')
const need = (ok, what) => { if (!ok) throw new Error (what) }
const same = (got, want, what) => need (got === want, what + '\n--- wanted\n' + want + '\n--- got\n' + got)
const x = (...a) => execFileSync ('xdotool', a.map (String), { encoding: 'utf8' }).trim ()

const browser = await chromium.launch ()
const context = await browser.newContext ({ viewport: { width: 1280, height: 860 }, deviceScaleFactor: process.env.SHOTS ? 2 : 1 })
await context.grantPermissions (['clipboard-read', 'clipboard-write'], { origin: new URL (url).origin })
const page = await context.newPage ()
page.setDefaultTimeout (10000)
// Each edit is answered late, by up to LAG ms: what is done in the meantime
// must not be lost, nor go to another control.
const lag = Number (process.env.LAG ?? 250)
await page.route ('**/api/edit', async (r) => { await new Promise ((k) => setTimeout (k, lag * Math.random ())) ; await r.continue () })
const errors = []
page.on ('pageerror', (e) => errors.push (e.message))
const shot = async (n) => { if (process.env.SHOTS) await page.screenshot ({ path: process.env.SHOTS + '/studio-' + n + '.png' }) }

async function until (f, what, limit = 10000) {
  for (const end = Date.now () + limit ; ;) {
    if (await f ()) return
    if (Date.now () > end) throw new Error ('waited in vain: ' + what + '\nstatus: ' + await page.locator ('#status').innerText () + '\n' + await page.locator ('#messages').innerText ())
    await page.waitForTimeout (30)
  }
}
const status = () => page.locator ('#status').innerText ()
const messages = () => page.locator ('#messages').innerText ()
const tree = async () => (await page.locator ('#tree button').evaluateAll ((l) => l.map ((b) => b.dataset.name))).join (' ')
const treeIs = (want) => until (async () => await tree () === want, 'components ' + want)
const code = () => page.locator ('#code').inputValue ()
const prop = (p) => page.locator ('[data-row="' + p + '"]').locator ('input, select')
const propIs = (p, want) => until (async () => await prop (p).inputValue () === want, p + ' = ' + want)
async function set (p, value) { await prop (p).fill (value) ; await prop (p).press ('Enter') ; await propIs (p, value) }
const choose = (n) => page.locator ('#tree [data-name=' + n + ']').click ()
async function at (px, py) { const b = await page.locator ('#glass').boundingBox () ; return [b.x + px, b.y + py] }
async function drag (a, b, c, d) {
  await page.mouse.move (...await at (a, b)) ; await page.mouse.down ()
  await page.mouse.move (...await at (c, d), { steps: 3 }) ; await page.mouse.up ()
}
async function draw (cls, a, b, c, d, want) {
  const tool = page.locator ('#palette [data-class=' + cls + ']')
  await page.locator ('#groups [data-group="' + await tool.getAttribute ('data-group') + '"]').click ()
  await tool.click ()
  await drag (a, b, c, d) ; await treeIs (want)
}
const save = async (want) => { await page.keyboard.press ('Control+s') ; await until (async () => (await status ()) === want, want) }

try {
  await page.goto (url)
  await treeIs ('Greet')

  // ---- a form is drawn ----
  await set ('Caption', "M9: it's a greeting")
  await draw ('Label', 16, 13, 120, 35, 'Greet Label1')              // both go to the 8 pixel grid
  await propIs ('Top', '16') ; await propIs ('Width', '104')
  await set ('Caption', 'Your name')
  await draw ('Edit', 16, 40, 304, 72, 'Greet Label1 Edit1')
  await set ('Name', 'Who') ; await treeIs ('Greet Label1 Who')
  await draw ('Panel', 8, 180, 200, 228, 'Greet Label1 Who Panel1')
  await page.locator ('#prop-Align').selectOption ('Bottom')
  await propIs ('Width', '320') ; await propIs ('Top', '192')
  await draw ('Button', 208, 200, 304, 232, 'Greet Label1 Who Panel1 Button1')
  await propIs ('Left', '208') ; await propIs ('Top', '8')           // its place in the panel
  await page.getByLabel ('Anchor Right').check ()
  await page.getByLabel ('Anchor Left').uncheck ()
  await set ('Name', 'Greet1')
  await until (async () => await status () === '', 'renamed')
  await set ('Name', 'Hello') ; await set ('Caption', 'Größe')
  await draw ('Label', 16, 88, 304, 112, 'Greet Label1 Who Panel1 Hello Label2')
  await set ('Name', 'Answer') ; await set ('Caption', '')
  await choose ('Who')
  await page.getByLabel ('Anchor Right').check ()
  // the form's corner is dragged: what is docked and anchored follows
  await choose ('Greet')
  await drag (320, 240, 400, 280)
  await propIs ('ClientWidth', '400') ; await propIs ('ClientHeight', '280')
  await choose ('Who') ; await propIs ('Width', '368')
  await choose ('Hello') ; await propIs ('Left', '288')

  // ---- keys, undo, copy and paste ----
  await page.mouse.click (...await at (300, 250))                    // the button, by a click on it
  await propIs ('Name', 'Hello')
  await page.keyboard.press ('Control+ArrowLeft') ; await page.keyboard.press ('Control+ArrowLeft')
  await propIs ('Left', '286')
  await page.keyboard.press ('Shift+ArrowRight') ; await propIs ('Width', '97')
  await page.keyboard.press ('Control+z') ; await propIs ('Left', '288') ; await propIs ('Width', '96')
  await page.keyboard.press ('Control+Shift+z') ; await propIs ('Left', '286') ; await propIs ('Width', '97')
  await page.keyboard.press ('Control+z') ; await propIs ('Left', '288')
  await page.keyboard.press ('Escape') ; await propIs ('Name', 'Panel1')
  await page.keyboard.press ('Control+c')
  await until (async () => (await page.evaluate (() => navigator.clipboard.readText ())).startsWith ('Panel Panel1\n'), 'copied')
  await page.keyboard.press ('Escape') ; await propIs ('Name', 'Greet')
  await page.keyboard.press ('Control+v')
  await treeIs ('Greet Label1 Who Panel1 Hello Answer Panel2 Hello1')
  await page.keyboard.press ('Delete') ; await treeIs ('Greet Label1 Who Panel1 Hello Answer')
  // a refusal is told, and changes nothing
  await choose ('Hello')
  await prop ('Width').fill ('wide') ; await prop ('Width').press ('Enter')
  await until (async () => (await status ()).includes ('expected a whole number'), 'a refusal')
  await prop ('Width').press ('Escape') ; await propIs ('Width', '96')

  // ---- a handler is written, first with a mistake ----
  await page.mouse.dblclick (...await at (300, 250))
  await until (async () => (await code ()).includes ('END HelloClick ;'), 'a handler')
  await until (() => page.evaluate (() => document.activeElement.id === 'code'), 'the cursor is in it')
  await page.keyboard.type ("Gui.SetText (f.ui.Answr, 'Hello, ' + Gui.GetText (f.ui.Who)) ;")
  await save ('saved, with mistakes')
  need ((await messages ()).includes ('Answr'), 'the compiler names the mistake')
  await page.locator ('#messages button').first ().click ()
  same (await page.evaluate (() => {
    const t = document.getElementById ('code'), line = t.value.slice (0, t.selectionStart).split ('\n').length
    return t.value.split ('\n')[line - 1].trim ().slice (0, 11)
  }), 'Gui.SetText', 'a click on it goes to the line')
  await until (async () => await page.locator ('#paint .kw').count () > 10, 'colours')
  await shot ('mistake')
  await page.locator ('#code').fill ((await code ()).replace ('Answr', 'Answer')
    .replace ('(f.ui.Who)) ;', "(f.ui.Who)) ;\n  Io.WriteLine ('greeted ' + Gui.GetText (f.ui.Who)) ;\n  Io.Flush ()")
    .replace ('IMPLEMENTATION MODULE GreetForm ;\n', 'IMPLEMENTATION MODULE GreetForm ;\n\nIMPORT Io ;\n'))
  await save ('saved')
  await page.keyboard.press ('F12')
  await shot ('form')

  // ---- and run, in the browser ----
  const looks = (p, frame) => p.locator (frame + ' [data-control]').evaluateAll ((l, frame) => l.map ((e) => {
    const f = document.querySelector (frame), o = f.getBoundingClientRect (), r = e.getBoundingClientRect ()
    return [e.className, r.x - o.x - f.clientLeft, r.y - o.y - f.clientTop, r.width, r.height, getComputedStyle (e).font].join (' ')
  }).join ('\n'), frame)
  const surface = await looks (page, '#surface')
  const heard = []
  const opened = context.waitForEvent ('page')
  await page.keyboard.press ('Control+F9')
  const web = await opened
  web.on ('console', (m) => heard.push (m.text ()))
  await web.waitForURL ('**/web/Greet/index.html', { timeout: 60000 })
  const client = web.locator ('.m9-client')
  await client.locator ('.m9-button').waitFor ()
  need (await web.evaluate (() => window.opener === null), 'the program cannot reach the designer')
  // the program fills its page: at the form's size, the menu bar above, it is as drawn
  const [fw, fh] = await web.locator ('.m9-main').evaluate ((el) => [Number (el.dataset.width), Number (el.dataset.height)])
  const bar = await web.locator ('.m9-main > .m9-bar').evaluate ((el) => Math.ceil (el.getBoundingClientRect ().height))
  await web.setViewportSize ({ width: fw, height: fh + bar }) ; await web.waitForTimeout (300)
  same (await looks (web, '.m9-client'), surface, 'the program looks as it was drawn')
  await client.locator ('.m9-edit').click () ; await web.keyboard.type ('Åsa')
  await web.getByRole ('button', { name: 'Größe' }).click ()
  await web.getByText ('Hello, Åsa').waitFor ()
  await until (() => heard.includes ('greeted Åsa'), 'the page wrote its line')
  if (process.env.SHOTS) await web.screenshot ({ path: process.env.SHOTS + '/studio-web.png' })
  await web.close ()

  // ---- and on the desktop ----
  await page.bringToFront ()
  await page.keyboard.press ('F9')
  await until (async () => await status () === 'running', 'it runs', 60000)
  const win = x ('search', '--sync', '--onlyvisible', '--name', '^M9').split ('\n')[0]
  try { x ('windowfocus', '--sync', win) } catch {}
  x ('mousemove', '--window', win, 60, 56, 'click', 1) ; x ('type', '--delay', 20, 'Bo')
  x ('mousemove', '--window', win, 330, 260, 'click', 1)
  await until (async () => (await messages ()).includes ('greeted Bo'), 'what it writes is shown while it runs')
  execFileSync (closewin, [win])
  await until (async () => await status () === 'the program ended', 'it ended')
  await page.keyboard.press ('F9')
  await until (async () => await status () === 'running', 'it runs again', 60000)
  x ('search', '--sync', '--onlyvisible', '--name', '^M9')
  await page.click ('#stop')
  await until (async () => await status () === 'stopped', 'stopped')
  need ((() => { try { return x ('search', '--onlyvisible', '--name', '^M9') === '' } catch { return true } }) (), 'Stop takes its window away')

  // ---- a hand edit survives, byte for byte ----
  const mine = read ('GreetForm.m9').replace ('BEGIN\n', "BEGIN   (* mine:   'odd'   spacing,\n\t  and END HelloClick ; in a comment *)\n\n\n")
    .replace ('END HelloClick ;\n', 'END HelloClick ;   (* here too *)\n\n   (* tail *)   \n')
  need (mine !== read ('GreetForm.m9'), 'the hand edit was made')
  fs.writeFileSync (dir + '/GreetForm.m9', mine)
  await page.evaluate (() => dispatchEvent (new Event ('focus')))
  await until (async () => await code () === mine, 'the designer takes the new file')
  await choose ('Who')
  await page.click ('#tab-events')
  await page.getByLabel ('OnChange: go to the handler').click ()
  await until (async () => (await code ()).includes ('END WhoChange ;'), 'a second handler')
  await until (async () => await prop ('OnChange').inputValue () === 'WhoChange', 'the form names it')
  await save ('saved')
  const head = 'PROCEDURE WhoChange (VAR f: Form ; sender: GreetUi.Control) RAISES Gui.GuiError'
  const now = read ('GreetForm.m9')
  need (now.includes (head + ' ;\n') && now.includes (head + ' =\n'), 'both headings are written')
  same (now.replace ('\n' + head + ' ;', '').replace ('\n\n' + head + ' =\nBEGIN\n  \nEND WhoChange ;', ''), mine, 'the hand edit survives')

  // ---- changed there and here: nothing is written over ----
  fs.writeFileSync (dir + '/GreetForm.m9', now + '(* theirs *)\n')
  await page.locator ('#code').press ('Control+End') ; await page.keyboard.type ('(* ours *)')
  await save ('not saved')
  same (read ('GreetForm.m9'), now + '(* theirs *)\n', 'the other version is kept')
  need ((await page.locator ('#notice').innerText ()).startsWith ('GreetForm.m9 was changed'), 'and it is told')
  await shot ('conflict')
  await page.getByRole ('button', { name: 'Take that version' }).click ()
  await until (async () => await code () === now + '(* theirs *)\n', 'the other version is taken')

  // ---- a file with the line ends of Windows keeps them ----
  const crlf = now.replaceAll ('\n', '\r\n')
  fs.writeFileSync (dir + '/GreetForm.m9', crlf)
  await page.evaluate (() => dispatchEvent (new Event ('focus')))
  await until (async () => await code () === now, 'it is taken')
  same (await page.locator ('#title').innerText (), 'Greet', 'and nobody has changed it')
  await choose ('Greet')
  await page.getByLabel ('OnClose: go to the handler').click ()
  await until (async () => (await code ()).includes ('END GreetClose ;'), 'a third handler')
  await until (async () => await prop ('OnClose').inputValue () === 'GreetClose', 'the form names it')
  await until (async () => await page.locator ('#paint').textContent () === await code () + '\n', 'what is painted is what is there')
  await save ('saved')
  same (read ('GreetForm.m9').replaceAll (head.replace ('WhoChange', 'GreetClose'), '').replaceAll ('\r\n', '\n'),
    (await code ()).replaceAll (head.replace ('WhoChange', 'GreetClose'), ''), 'its text')
  need (!/[^\r]\n/.test (read ('GreetForm.m9')), 'every line ends as before')

  need (errors.length === 0, 'errors in the page: ' + errors)
  console.log ('studio: drawn, written, run in the browser and on the desktop, edited by hand')
} catch (e) {
  console.error ('studio: FAIL: ' + e.message + '\n' + errors.join ('\n'))
  if (process.env.SHOTS) await page.screenshot ({ path: process.env.SHOTS + '/studio-fail.png' }).catch (() => {})
  process.exitCode = 1
} finally { await browser.close () }
