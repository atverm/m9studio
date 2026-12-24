// gui.js is the page's half of Gui: the controls are HTML elements, and
// their events are handed to the M9 program, which is WebAssembly.
//
//   import { start } from './gui.js'
//   start ('guimean.wasm', document.getElementById ('app'))

const Click = 0, Change = 1, Closed = 2        // Gui.Event, in its order
const Resized = 3                              // Gui's own
const KLabel = 0, KEdit = 1, KButton = 2, KPanel = 3     // Gui's kinds
const ENOSYS = 52, EBADF = 8                   // WASI's errno

class Parked extends Error {}                  // thrown by park, caught by start
class Exit extends Error { constructor (code) { super ('exit ' + code) ; this.code = code } }

// A control of one of Gui's kinds, without its text, place or events.
// The designer's surface is made of the same ones (studio/studio.js).
export function element (kind) {
  const el = document.createElement (['div', 'input', 'button', 'div'][kind])
  el.className = ['m9-label', 'm9-edit', 'm9-button', 'm9-panel'][kind]
  if (kind === KEdit) el.type = 'text'
  if (kind === KButton) el.type = 'button'
  return el
}

export async function start (url, root) {
  const items = []                             // control number -> element; 0 is the window
  const utf8 = new TextDecoder (), toUtf8 = new TextEncoder ()
  let wasm = null, stopped = false, said = ''
  let client = null, wide = 0, high = 0        // the window's inside, and its size as Gui last heard

  // The memory's buffer is a new one after each growth: never keep a view.
  const view = () => new DataView (wasm.memory.buffer)
  const bytes = (p, n) => new Uint8Array (wasm.memory.buffer, p, n)
  const str = (p, n) => utf8.decode (bytes (p, n))

  const shown = (el) =>
    el === items[0] ? el.querySelector ('.m9-title').textContent
    : el.tagName === 'INPUT' ? el.value : el.textContent
  const show = (el, s) => {
    if (el === items[0]) { el.querySelector ('.m9-title').textContent = s ; document.title = s }
    else if (el.tagName === 'INPUT') el.value = s
    else el.textContent = s
  }

  const place = (el, x, y, w, h) =>
    Object.assign (el.style, { left: x + 'px', top: y + 'px', width: w + 'px', height: h + 'px' })

  // A program that traps has lost its stack: it gets no more events, and
  // the page says so instead of going quiet.
  function stop (why) {
    stopped = true
    console.error (why)
    const p = document.createElement ('pre')
    p.className = 'm9-stopped' ; p.setAttribute ('role', 'alert')
    p.textContent = 'The program stopped.\n' + said + (why && why.message ? why.message : why)
    root.append (p)
  }

  function deliver (control, event) {
    if (stopped) return
    try { if (wasm.m9gui_event (control, event) !== 0) stop ('a handler let an exception escape') }
    catch (e) { stop (e) }
  }

  const gui = {
    open (p, n, w, h) {
      if (items.length > 0) return -1
      const win = document.createElement ('section')
      win.className = 'm9-window'
      const title = document.createElement ('h1') ; title.className = 'm9-title'
      client = document.createElement ('div') ; client.className = 'm9-client'
      client.style.width = w + 'px' ; client.style.height = h + 'px'
      wide = w ; high = h
      win.append (title, client)
      items.push (win)
      show (win, str (p, n))
      return 0
    },
    add (kind, parent, p, n, x, y, w, h) {
      const into = parent === 0 ? client : items[parent]
      if (!into || (parent !== 0 && into.className !== 'm9-panel')) return -1
      const el = element (kind)
      const id = items.length
      el.dataset.control = id
      place (el, x, y, w, h)
      if (kind === KEdit) el.addEventListener ('input', () => deliver (id, Change))
      if (kind === KButton) el.addEventListener ('click', () => deliver (id, Click))
      if (kind === KLabel) el.setAttribute ('aria-live', 'polite')   // a result is read out
      items.push (el)
      if (kind !== KPanel) show (el, str (p, n))
      into.append (el)
      return id
    },
    bounds (c, x, y, w, h) { if (c === 0 || !items[c]) return -1 ; place (items[c], x, y, w, h) ; return 0 },
    width: () => wide,
    height: () => high,
    set_text (c, p, n) { const el = items[c] ; if (!el) return -1 ; show (el, str (p, n)) ; return 0 },
    text_len (c) { const el = items[c] ; return el ? toUtf8.encode (shown (el)).length : -1 },
    text (c, p, cap) {
      const el = items[c] ; if (!el) return -1
      const b = toUtf8.encode (shown (el)).subarray (0, cap)
      bytes (p, b.length).set (b)
      return b.length
    },
    show () {
      if (items.length === 0) return -1
      root.append (items[0])
      new ResizeObserver (() => {
        if (client.clientWidth === wide && client.clientHeight === high) return
        wide = client.clientWidth ; high = client.clientHeight
        deliver (0, Resized)
      }).observe (client)
      addEventListener ('pagehide', () => deliver (0, Closed), { once: true })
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
