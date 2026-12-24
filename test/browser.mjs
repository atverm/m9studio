// browser.mjs DIR STEPS [SHOT] serves DIR, opens its page in Chromium,
// feeds it STEPS (native.sh says what they are), and prints what the
// program printed.  Everything else goes to stderr.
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
await new Promise ((ok) => server.listen (0, '127.0.0.1', ok))

const browser = await chromium.launch ()
let bad = 0
const need = (ok, what) => { if (!ok) { console.error ('browser: FAIL: ' + what) ; bad = 1 } }
try {
  const page = await browser.newPage ({ viewport: { width: 760, height: 420 }, deviceScaleFactor: 2 })
  page.setDefaultTimeout (10000)
  let printed = 0
  page.on ('console', (m) => {
    if (m.type () === 'log') { printed++ ; console.log (m.text ()) } else console.error (m.text ())
  })
  page.on ('pageerror', (e) => need (false, 'page error: ' + e))
  await page.goto (`http://127.0.0.1:${server.address ().port}/`)
  let inside = await page.locator ('.m9-client').boundingBox ()
  for (const line of fs.readFileSync (steps, 'utf8').trimEnd ().split ('\n')) {
    const at = line.indexOf (' '), step = at < 0 ? line : line.slice (0, at), arg = line.slice (at + 1)
    if (step === 'click') {
      const [x, y] = arg.split (' ').map (Number)
      await page.mouse.click (inside.x + x, inside.y + y)
    } else if (step === 'type') await page.keyboard.type (arg)
    else if (step === 'key') await page.keyboard.press (arg === 'space' ? 'Space' : arg)
    else if (step === 'all') await page.keyboard.press ('Control+a')
    else if (step === 'resize') {
      // what dragging the window's corner does
      await page.locator ('.m9-client').evaluate ((el, [w, h]) => { el.style.width = w + 'px' ; el.style.height = h + 'px' }, arg.split (' '))
      await page.waitForTimeout (100)
      inside = await page.locator ('.m9-client').boundingBox ()
    } else if (step === 'lines') {
      for (let i = 0 ; printed < Number (arg) && i < 100 ; i++) await page.waitForTimeout (50)
      need (printed >= Number (arg), 'no line ' + arg)
    } else if (step === 'shot') { if (shot) { await page.screenshot ({ path: shot }) ; shot = shot.replace ('.png', '2.png') } }
    else need (false, 'no such step: ' + step)
  }
  need (await page.locator ('.m9-stopped').count () === 0, 'the program stopped')
  // The event a page gets when it is left.  Really leaving it works too,
  // but the console of a page that is going away is not heard here.
  await page.evaluate (() => dispatchEvent (new PageTransitionEvent ('pagehide')))
} finally { await browser.close () ; server.close () }
process.exitCode = bad
