// browser.mjs DIR STEPS [SHOT] serves DIR, opens its page in Chromium,
// (DIR may be an address instead, of a page that a server serves: m9serve's),
// feeds it STEPS (native.sh says what they are; select X Y N picks the
// N-th choice, from 0, of the combo or list at X Y, here only), and prints
// what the program printed.  Everything else goes to stderr.
// M9_CDP=http://127.0.0.1:PORT drives a browser already running instead.
import http from 'node:http'
import fs from 'node:fs'
import path from 'node:path'
import { createRequire } from 'node:module'
const { chromium } = createRequire (import.meta.url) (process.env.PLAYWRIGHT || 'playwright')

let [dir, steps, shot] = process.argv.slice (2)
const types = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.wasm': 'application/wasm' }
const server = http.createServer ((q, r) => {
  const f = path.join (dir, path.basename (q.url) || 'index.html')
  if (!fs.existsSync (f)) { r.writeHead (404) ; r.end () ; return }
  r.writeHead (200, { 'content-type': types[path.extname (f)] || 'application/octet-stream' })
  r.end (fs.readFileSync (f))
})
if (!dir.startsWith ('http')) await new Promise ((ok) => server.listen (0, '127.0.0.1', ok))

// M9_CDP names a browser that runs already (an address of its DevTools
// protocol: Edge on Windows, test/winpage.sh), in place of Playwright's own
const browser = process.env.M9_CDP ? await chromium.connectOverCDP (process.env.M9_CDP) : await chromium.launch ()
let bad = 0
const saved = []
const need = (ok, what) => { if (!ok) { console.error ('browser: FAIL: ' + what) ; bad = 1 } }
try {
  // M9_DARK=1: the page in the browser's dark scheme
  const page = await browser.newPage ({ viewport: { width: 760, height: 600 }, deviceScaleFactor: 2, colorScheme: process.env.M9_DARK ? 'dark' : 'light' })
  page.setDefaultTimeout (10000)
  let printed = 0
  const lines = []
  let since = 0                                  // where the next `until' looks from
  let ready = false                              // what a first run says is not heard
  page.on ('console', (m) => {
    if (!ready) return
    if (m.type () === 'log') { printed++ ; lines.push (m.text ()) ; console.log (m.text ()) } else console.error (m.text ())
  })
  page.on ('pageerror', (e) => { if (ready) need (false, 'page error: ' + e) })
  // The main window fills the page.  A first run says how large the form
  // is and how high its menu bar; the page is made that size, the menu
  // bar above, as a window is on the desktop, and the program starts again
  // in it: so it lays itself out as there, and hears no Resize of the start.
  const fit = async (w, h) => {
    const bar = await page.locator ('.m9-main > .m9-bar').evaluate ((el) => Math.ceil (el.getBoundingClientRect ().height))
    await page.setViewportSize ({ width: Number (w), height: Number (h) + bar }) ; await page.waitForTimeout (100)
  }
  const drawn = () => page.waitForFunction (() => document.querySelector ('.m9-main .m9-client [data-control]'))
  await page.goto (dir.startsWith ('http') ? dir : `http://127.0.0.1:${server.address ().port}/`)
  await drawn ()
  const [w0, h0] = await page.locator ('.m9-main').evaluate ((el) => [el.dataset.width, el.dataset.height])
  await fit (w0, h0)
  await page.reload ({ waitUntil: 'commit' })     // the first run's last words (a CloseQuery) are not heard
  ready = true
  await drawn ()
  const chooser = page.waitForEvent ('filechooser') ; chooser.catch (() => {})
  let win = page.locator ('.m9-window').first ()
  let inside = await win.locator ('.m9-client').boundingBox ()
  for (const line of fs.readFileSync (steps, 'utf8').trimEnd ().split ('\n')) {
    const part = (s) => { const at = s.indexOf (' ') ; return at < 0 ? [s, ''] : [s.slice (0, at), s.slice (at + 1)] }
    let [step, arg] = part (line)
    if (['desktop', 'linux', 'windows'].includes (step)) continue
    if (step === 'page') [step, arg] = part (arg)
    if (step === 'window') {
      win = arg ? page.locator ('.m9-window[open]').filter ({ has: page.locator ('.m9-title').getByText (arg, { exact: true }) }) : page.locator ('.m9-window').first ()
      inside = await win.locator ('.m9-client').boundingBox ()
    } else if (step === 'gone') {
      await win.waitFor ({ state: 'hidden' })
      win = page.locator ('.m9-window').first () ; inside = await win.locator ('.m9-client').boundingBox ()
    } else if (step === 'close') {
      // the main window has no button for it: the page is asked if it may be left
      if (await win.locator ('.m9-close').count () > 0) await win.locator ('.m9-close').click ()
      else await page.evaluate (() => dispatchEvent (new Event ('beforeunload', { cancelable: true })))
    }
    else if (step === 'move') {
      const [x, y] = arg.split (' ').map (Number)
      await page.mouse.move (inside.x + x, inside.y + y)
    } else if (step === 'click' || step === 'rclick') {
      const [x, y] = arg.split (' ').map (Number)
      await page.mouse.click (inside.x + x, inside.y + y, { button: step === 'click' ? 'left' : 'right' })
    } else if (step === 'sclick') {
      const [x, y] = arg.split (' ').map (Number)
      await page.keyboard.down ('Shift') ; await page.mouse.click (inside.x + x, inside.y + y) ; await page.keyboard.up ('Shift')
    } else if (step === 'dblclick') {
      const [x, y] = arg.split (' ').map (Number)
      await page.mouse.dblclick (inside.x + x, inside.y + y, { delay: 40 })
    } else if (step === 'drag') {
      const [x, y, x2, y2] = arg.split (' ').map (Number)
      await page.mouse.move (inside.x + x, inside.y + y) ; await page.mouse.down ()
      await page.mouse.move (inside.x + x2, inside.y + y2, { steps: 5 }) ; await page.mouse.up ()
    } else if (step === 'select') {
      // a choice of a combo or a list by its place, N from 0: the page's are
      // the browser's own lists, which open where no click reaches them
      const [x, y, n] = arg.split (' ').map (Number)
      await page.evaluate (([x, y, n]) => {
        const at = document.elementFromPoint (x, y)
        const pick = at.tagName === 'SELECT' ? at : at.closest ('div').querySelector ('select')
        pick.selectedIndex = n ; pick.dispatchEvent (new Event ('change'))
      }, [inside.x + x, inside.y + y, n])
    } else if (step === 'until') {
      // a line the program prints, as native.sh waits for it
      const seen = () => lines.indexOf (arg, since)
      for (let i = 0 ; seen () < 0 && i < 400 ; i++) await page.waitForTimeout (50)
      need (seen () >= 0, 'no line ' + arg)
      if (bad) break
      since = seen () + 1
    } else if (step === 'wheel') {
      // a turn away from the user is a negative deltaY, as a browser has it
      const [x, y, n] = arg.split (' ').map (Number)
      await page.mouse.move (inside.x + x, inside.y + y)
      for (let i = 0 ; i < Math.abs (n) ; i++) { await page.mouse.wheel (0, n > 0 ? -100 : 100) ; await page.waitForTimeout (150) }
    } else if (step === 'wait') await page.waitForTimeout (1000 * Number (arg))
    else if (step === 'choose') await (await chooser).setFiles (path.join (path.dirname (steps), arg))
    else if (step === 'save') {
      const got = page.waitForEvent ('download')
      await page.locator ('.m9-ask input').fill (arg) ; await page.locator ('.m9-ask button').first ().click ()
      const file = await got
      saved.push (`file ${file.suggestedFilename ()}: ${fs.readFileSync (await file.path (), 'utf8').trimEnd ()}`)
    } else if (step === 'type') await page.keyboard.type (arg)
    else if (step === 'key') await page.keyboard.press ({ space: 'Space', Return: 'Enter' }[arg] ?? arg)
    else if (step === 'all') await page.keyboard.press ('Control+a')
    else if (step === 'resize') {
      // the main window: the page made that size; a dialog: what dragging its corner does
      const [w, h] = arg.split (' ')
      if (await win.evaluate ((el) => el.classList.contains ('m9-main'))) await fit (w, h)
      else { await win.locator ('.m9-client').evaluate ((el, [w, h]) => { el.style.width = w + 'px' ; el.style.height = h + 'px' }, [w, h]) ; await page.waitForTimeout (100) }
      inside = await win.locator ('.m9-client').boundingBox ()
    } else if (step === 'lines') {
      for (let i = 0 ; printed < Number (arg) && i < 100 ; i++) await page.waitForTimeout (50)
      need (printed >= Number (arg), 'no line ' + arg)
      if (bad) break
    } else if (step === 'shot') { if (shot) { await page.screenshot ({ path: shot }) ; shot = shot.replace ('.png', '2.png') } }
    else need (false, 'no such step: ' + step)
  }
  need (await page.locator ('.m9-stopped').count () === 0, 'the program stopped')
  // The event a page gets when it is left.  Really leaving it works too,
  // but the console of a page that is going away is not heard here.
  await page.evaluate (() => dispatchEvent (new PageTransitionEvent ('pagehide')))
  for (const s of saved) console.log (s)
} finally { await browser.close () ; if (server.listening) server.close () }
process.exitCode = bad
