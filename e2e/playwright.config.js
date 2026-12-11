// @ts-check
const { defineConfig } = require('@playwright/test')

const port = process.env.E2E_PORT || 3100

module.exports = defineConfig({
  testDir: './tests',
  // every test resets the one shared database, so run them one at a time
  workers: 1,
  fullyParallel: false,
  timeout: 120 * 1000,
  expect: { timeout: 15 * 1000 },
  retries: 0,
  reporter: [['list'], ['html', { open: 'never' }]],
  use: {
    baseURL: `http://127.0.0.1:${port}`,
    viewport: { width: 1280, height: 800 },
    // users get their own browser contexts (see fixtures.js), which record their own video
    video: 'on',
    trace: 'on',
    screenshot: 'on',
    actionTimeout: 15 * 1000,
    launchOptions: {
      // slow enough to follow in the videos; E2E_SLOWMO=0 for full speed
      slowMo: Number(process.env.E2E_SLOWMO || 250)
    }
  }
})
