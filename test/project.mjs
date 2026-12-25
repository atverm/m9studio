// project.mjs URL DIR URL2 DIR2 drives the designer on two projects, as a
// person does: a copy of examples/Notes.project in DIR, and New.project in
// DIR2, which was not there.  stage4.sh starts them and says what it holds.
import fs from 'node:fs'
import { createRequire } from 'node:module'
const { chromium } = createRequire (import.meta.url) (process.env.PLAYWRIGHT || 'playwright')

const [url, dir, url2, dir2] = process.argv.slice (2)
const read = (f) => fs.readFileSync (dir + '/' + f, 'utf8')
const need = (ok, what) => { if (!ok) throw new Error (what) }
const browser = await chromium.launch ()
const context = await browser.newContext ({ viewport: { width: 1280, height: 860 }, deviceScaleFactor: process.env.SHOTS ? 2 : 1 })
let page = await context.newPage ()
const errors = [], answers = []
function listen () {
  page.setDefaultTimeout (10000)
  page.on ('pageerror', (e) => errors.push (e.message))
  page.on ('dialog', (d) => d.type () === 'prompt' ? d.accept (answers.shift ()) : d.accept ())
}
listen ()
async function until (f, what, limit = 10000) {
  for (const end = Date.now () + limit ; ;) {
    if (await f ()) return
    if (Date.now () > end) throw new Error ('waited in vain: ' + what + '\nstatus: ' + await page.locator ('#status').innerText () + '\n' + await page.locator ('#messages').innerText ())
    await page.waitForTimeout (30)
  }
}
const text = (s) => page.locator (s).innerText ()
const formsAre = (want) => until (async () => (await page.locator ('#forms [data-form]').allInnerTexts ()).join (' ') === want, 'forms ' + want)
const on = (want) => until (async () => await page.locator ('#tree button').first ().getAttribute ('data-name') === want, 'the form ' + want)
async function turn (f) { await page.locator ('#forms [data-form=' + f + ']').click () ; await on (f) }
const choose = (n) => page.locator ('#tree [data-name=' + n + ']').click ()
const prop = (p) => page.locator ('[data-row="' + p + '"]').locator ('input, select')
async function set (p, v) { await prop (p).fill (v) ; await prop (p).press ('Enter') ; await until (async () => await prop (p).inputValue () === v, p + ' = ' + v) }
const code = () => page.locator ('#code').inputValue ()
const saveIs = async (want) => { await page.keyboard.press ('Control+s') ; await until (async () => await text ('#status') === want, want) }
const shot = async (n) => { if (process.env.SHOTS) await page.screenshot ({ path: process.env.SHOTS + '/project-' + n + '.png' }) }

try {
  await page.goto (url)
  await on ('Main') ; await formsAre ('Main Note Find About')

  const box = (s) => page.locator (s).boundingBox ()
  const main = await box ('main'), tabs = await box ('#tab-form'), rows = await box ('#forms'), desk = await box ('#design')
  need (tabs.y >= rows.y + rows.height && desk.y > tabs.y && desk.width === main.width && desk.height > main.height / 2, 'the rows of tabs stand above the form')

  // ---- each form has its own text, code and undo ----
  await choose ('NewButton') ; await set ('Caption', 'Add')
  await turn ('About')
  need ((await code ()).includes ('MODULE AboutForm'), 'the code goes with the form')
  await choose ('Says') ; await set ('Caption', 'One')
  await set ('Caption', 'Two')
  await formsAre ('• Main Note Find About')
  await turn ('Main')
  await choose ('NewButton') ; need (await prop ('Caption').inputValue () === 'Add', 'an edit is there when one comes back')
  await formsAre ('Main Note Find • About')
  await page.click ('#undo')
  await until (async () => await prop ('Caption').inputValue () === 'New...', 'undo takes this form back')
  await page.click ('#redo')
  await until (async () => await prop ('Caption').inputValue () === 'Add', 'and redo')

  // ---- one Save is for them all ----
  await saveIs ('saved')
  await formsAre ('Main Note Find About')
  need (read ('Main.form').includes ("Caption = 'Add'") && read ('About.form').includes ("Caption = 'Two'"), 'both forms are written')
  need (read ('AboutUi.m9').includes ("'Two'") && read ('MainUi.m9').includes ("'Add'"), 'and what is made of them')

  // ---- a mistake in another form's code leads there ----
  await turn ('Find')
  await page.click ('#tab-code')
  await page.locator ('#code').fill ((await code ()).replace ('MainUi.Get ().Titles', 'MainUi.Get ().Titel'))
  await turn ('Note')
  await saveIs ('saved, with mistakes')
  need ((await text ('#messages')).includes ('Titel'), 'the mistake is told')
  await page.locator ('#messages button').first ().click () ; await on ('Find')
  need ((await page.evaluate (() => {
    const t = document.getElementById ('code'), n = t.value.slice (0, t.selectionStart).split ('\n').length ; return t.value.split ('\n')[n - 1]
  })).includes ('Titel'), 'and a click goes to its line')
  await page.locator ('#code').fill ((await code ()).replace ('Titel', 'Titles'))
  await saveIs ('saved')

  // ---- changed by another program while it was put away ----
  await page.locator ('#code').press ('Control+End') ; await page.keyboard.type ('(* ours *)')
  await turn ('Main')
  const theirs = read ('FindForm.m9') + '(* theirs *)\n'
  fs.writeFileSync (dir + '/FindForm.m9', theirs)
  await page.keyboard.press ('Control+s') ; await on ('Find')
  await until (async () => (await text ('#notice')).startsWith ('FindForm.m9 was changed'), 'it is asked about at its form')
  need (read ('FindForm.m9') === theirs, 'and not written over')
  await page.getByRole ('button', { name: 'Take that version' }).click ()
  await until (async () => (await code ()).endsWith ('(* theirs *)\n'), 'that version is taken')

  // ---- a form more, and shown by another ----
  answers.push ('WHILE', 'main', 'Extra')
  await page.getByRole ('button', { name: 'New form' }).click ()
  await until (async () => (await text ('#status')).includes ('cannot') || (await text ('#status')).includes ('expected'), 'a bad name is refused')
  await page.getByRole ('button', { name: 'New form' }).click ()
  await until (async () => (await text ('#status')).includes ('already'), 'a name that is taken is refused')
  await page.getByRole ('button', { name: 'New form' }).click ()
  await on ('Extra') ; await formsAre ('Main Note Find About Extra')
  await page.click ('#tab-form')
  await set ('Caption', 'Something more')
  await page.click ('#tab-events')
  await page.getByLabel ('OnShow: go to the handler').click ()
  await until (async () => (await code ()).includes ('END ExtraShow ;'), 'its first handler')
  // as a hand does: the keys wait for the cursor, which comes once the form has the handler's name too
  await until (() => page.evaluate (() => document.activeElement?.id === 'code'), 'the cursor in the code')
  await page.keyboard.type ("Gui.SetText (f.ui.Extra, 'Something else') ;")
  await turn ('Main')
  await page.click ('#tab-code')
  await page.locator ('#code').fill ((await code ()).replace ('IMPORT FindUi ;', 'IMPORT FindUi ;\nIMPORT ExtraUi ;')
    .replace ('AboutUi.Get ().About)\nEND', 'ExtraUi.Get ().Extra)\nEND'))
  await saveIs ('saved')
  need (read ('Notes.project').includes ("(* one note, asked for with ShowModal *)\n") && read ('Notes.project').includes ('  form Extra\nend'), "the project's text keeps the rest")
  await page.click ('#tab-form') ; await shot ('designer')

  // ---- and run ----
  const opened = context.waitForEvent ('page')
  await page.keyboard.press ('Control+F9')
  const web = await opened
  await web.waitForURL ('**/web/Notes/index.html', { timeout: 60000 })
  await web.getByRole ('menuitem', { name: 'Help' }).click ()
  await web.getByRole ('menuitem', { name: 'About' }).click ()
  await web.locator ('dialog[open] .m9-title').getByText ('Something else').waitFor ()
  await web.close ()

  // ---- a form less; its files stay ----
  await page.bringToFront ()
  await page.click ('#tab-code')
  await page.locator ('#code').fill ((await code ()).replace ('IMPORT ExtraUi ;\n', '').replace ('ExtraUi.Get ().Extra', 'AboutUi.Get ().About'))
  await turn ('Extra')
  await page.getByRole ('button', { name: 'Remove form' }).click ()
  await on ('Main') ; await formsAre ('Main Note Find About')
  await saveIs ('saved')
  need (!read ('Notes.m9').includes ('Extra') && read ('Extra.form') !== '', 'it is out of the program, and its file is there')

  // ---- a project that was not there ----
  await page.close () ; page = await context.newPage () ; listen ()
  await page.goto (url2) ; await on ('Main') ; await formsAre ('Main')
  await set ('Caption', 'New')
  await saveIs ('saved')
  need (['New.project', 'Main.form', 'MainForm.m9', 'MainUi.m9', 'New.m9'].every ((f) => fs.existsSync (dir2 + '/' + f)), 'its files are written')
  await page.getByRole ('button', { name: 'Remove form' }).click ()
  await until (async () => (await text ('#status')).includes ('has a form at least'), 'the last form stays')

  need (errors.length === 0, 'errors in the page: ' + errors)
  console.log ('project: forms edited side by side, saved at once, added, run and removed')
} catch (e) {
  console.error ('project: FAIL: ' + e.message + '\n' + errors.join ('\n'))
  if (process.env.SHOTS) await page.screenshot ({ path: process.env.SHOTS + '/project-fail.png' }).catch (() => {})
  process.exitCode = 1
} finally { await browser.close () }
