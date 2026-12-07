import assert from 'node:assert/strict'
import { chromium } from 'playwright-core'

const url = process.env.EMBERBOUND_URL ?? 'http://localhost:3000'
const results = []
const errors = []
const registryResponse = await fetch(new URL('assets/registry.json', url))
assert.equal(registryResponse.ok, true)
const { assets } = await registryResponse.json()
const isReady = (id) => assets.some((asset) => asset.id === id && asset.status === 'ready')

const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM_PATH ?? '/usr/bin/chromium',
  args: ['--enable-unsafe-swiftshader', '--use-angle=swiftshader'],
})

function watchErrors(page, profile) {
  page.on('pageerror', (error) => errors.push(`${profile}: ${error.message}`))
  page.on('requestfailed', (request) => {
    if (request.failure()?.errorText !== 'net::ERR_ABORTED') errors.push(`${profile}: ${request.url()} ${request.failure()?.errorText}`)
  })
  page.on('response', (response) => {
    if (response.status() >= 400) errors.push(`${profile}: HTTP ${response.status()} ${response.url()}`)
  })
}

async function waitForValue(page, field, comparison, value) {
  await page.waitForFunction(({ field, comparison, value }) => {
    const raw = document.querySelector('[data-testid="game-status"]')?.dataset[field]
    if (raw === undefined) return false
    const actual = Number(raw)
    if (comparison === 'above') return actual > value
    if (comparison === 'below') return actual < value
    return actual !== value
  }, { field, comparison, value }, { timeout: 15_000 })
}

async function state(page, field) {
  const value = await page.getByTestId('game-status').evaluate((element, key) => element.dataset[key], field)
  assert.ok(value !== undefined && Number.isFinite(Number(value)), `Invalid game state field: ${field}`)
  return Number(value)
}

async function launch(page, cadet) {
  const start = Date.now()
  await page.getByTestId('launch').click()
  await page.waitForFunction(() => document.querySelector('[data-testid="app"]')?.dataset.screen === 'training')
  await page.getByTestId('game-canvas').waitFor({ state: 'visible' })
  await page.locator('[data-testid=game-status][data-ready=true]').waitFor({ timeout: 25_000 })
  assert.equal(await page.locator('.cadet-status').textContent(), cadet === 'female' ? 'Female cadet' : 'Male cadet')
  assert.equal(await page.getByTestId('game-status').getAttribute('data-camera'),
    isReady(`cadet-${cadet}`) ? 'third-person' : 'first-person')
  return Date.now() - start
}

async function waitForAnimation(page, cadet, animation) {
  if (isReady(`cadet-${cadet}`)) {
    await page.locator(`[data-testid="game-status"][data-rider-animation="${animation}"]`).waitFor()
  }
}

async function measure(page, profile, launchMs) {
  const render = await page.getByTestId('game-canvas').evaluate(async (canvas) => {
    const intervals = []
    let previous = await new Promise(requestAnimationFrame)
    const start = previous
    while (previous - start < 4000) {
      const next = await new Promise(requestAnimationFrame)
      intervals.push(next - previous)
      previous = next
    }
    const sorted = intervals.toSorted((a, b) => a - b)
    return {
      viewport: `${innerWidth}×${innerHeight}`,
      canvas: `${canvas.width}×${canvas.height}`,
      meanFps: Math.round(1000 * intervals.length / (previous - start) * 10) / 10,
      p95FrameMs: Math.round(sorted[Math.ceil(sorted.length * 0.95) - 1] * 10) / 10,
      frames: intervals.length,
    }
  })
  results.push({ profile, launchMs, ...render })
}

try {
  const desktop = await browser.newPage({ viewport: { width: 1280, height: 720 } })
  watchErrors(desktop, 'Desktop')
  await desktop.goto(url)
  await desktop.getByTestId('controls').click()
  await desktop.getByTestId('game-dialog').waitFor({ state: 'visible' })
  await desktop.getByRole('button', { name: 'Close dialog' }).click()
  await desktop.locator('[data-cadet="female"]').click()
  assert.equal(await desktop.getByRole('radio', { name: 'Female cadet', exact: true }).isChecked(), true)
  const desktopLaunch = await launch(desktop, 'female')
  await waitForAnimation(desktop, 'female', 'idle')
  const startZ = await state(desktop, 'z')
  await desktop.keyboard.down('w')
  await waitForValue(desktop, 'z', 'above', startZ + 0.2)
  await waitForValue(desktop, 'speed', 'above', 2)
  await waitForAnimation(desktop, 'female', 'walk')
  await desktop.keyboard.down('Shift')
  await waitForValue(desktop, 'speed', 'above', 5)
  await waitForAnimation(desktop, 'female', 'run')
  await desktop.keyboard.up('Shift')
  await desktop.keyboard.up('w')
  await desktop.keyboard.press('Space')
  await waitForValue(desktop, 'y', 'above', 0.1)
  await waitForValue(desktop, 'y', 'below', 0.01)
  if (isReady('cadet-female')) {
    await desktop.keyboard.press('q')
    await waitForAnimation(desktop, 'female', 'combat')
    await waitForAnimation(desktop, 'female', 'idle')
  }
  const heading = await state(desktop, 'heading')
  await desktop.mouse.move(730, 380)
  await desktop.mouse.down()
  await desktop.mouse.move(845, 390, { steps: 4 })
  await desktop.mouse.up()
  await waitForValue(desktop, 'heading', 'different', heading)
  if (!isReady('black-dragon')) {
    await desktop.keyboard.press('e')
    await desktop.getByText(/Dragon interactions open when/).waitFor()
  }
  await desktop.getByTestId('pause').click()
  await desktop.getByRole('button', { name: 'Resume training' }).click()
  await measure(desktop, 'Desktop Chromium', desktopLaunch)
  await desktop.close()

  const mobile = await browser.newPage({
    viewport: { width: 844, height: 390 },
    deviceScaleFactor: 2,
    isMobile: true,
    hasTouch: true,
  })
  watchErrors(mobile, 'Mobile')
  await mobile.goto(url)
  assert.equal(await mobile.getByRole('radio', { name: 'Male cadet', exact: true }).isChecked(), true)
  const mobileLaunch = await launch(mobile, 'male')
  const stick = mobile.getByTestId('touch-move')
  await stick.waitFor({ state: 'visible' })
  const bounds = await stick.boundingBox()
  assert.ok(bounds)
  const x = bounds.x + bounds.width / 2
  const y = bounds.y + bounds.height / 2
  const input = await mobile.context().newCDPSession(mobile)
  const initialZ = await state(mobile, 'z')
  await input.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y }] })
  await input.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ x, y: y - 35 }] })
  await waitForValue(mobile, 'z', 'above', initialZ + 0.2)
  await waitForAnimation(mobile, 'male', 'walk')
  await input.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] })
  await mobile.getByTestId('touch-jump').tap()
  await waitForValue(mobile, 'y', 'above', 0.08)
  await waitForValue(mobile, 'y', 'below', 0.01)

  const mobileHeading = await state(mobile, 'heading')
  await input.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x: 600, y: 190 }] })
  await input.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ x: 670, y: 200 }] })
  await input.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] })
  await waitForValue(mobile, 'heading', 'different', mobileHeading)
  await measure(mobile, 'Mobile landscape emulation', mobileLaunch)
  await mobile.setViewportSize({ width: 390, height: 844 })
  await mobile.getByText(/Rotate for a wider field of view/).waitFor({ state: 'visible' })
  assert.deepEqual(errors, [])
  console.log(JSON.stringify(results, null, 2))
  console.log('Desktop and landscape touch smoke tests passed.')
} finally {
  await browser.close()
}
