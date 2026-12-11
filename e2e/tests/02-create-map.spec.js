const { test, expect, step, newMap, waitForMap, sql } = require('../fixtures')

test('2. create a map and set it up', async ({ as }) => {
  const page = await as('user')
  page.on('dialog', dialog => dialog.accept())

  const mapId = await step(page, 'start a new map', () => newMap(page))
  const map = column => sql(`select ${column} from maps where id = ${mapId}`)
  expect(map('name')).toBe('Untitled Map')

  await step(page, 'the info box opens and asks for a name; click it and call it "E2E Test Map"', async () => {
    await expect(page.locator('.mapInfoBox')).toBeVisible()
    await expect(page.locator('.mapInfoBox')).toContainText('Click here to name this map')
    await page.locator('#mapInfoName').click()
    const name = page.locator('#mapInfoName textarea')
    await expect(name).toBeVisible()
    await name.fill('E2E Test Map')
    await name.press('Enter')
    await expect.poll(() => map('name')).toBe('E2E Test Map')
  })

  await step(page, 'add a description', async () => {
    await page.locator('#mapInfoDesc').click()
    const desc = page.locator('#mapInfoDesc textarea')
    await expect(desc).toBeVisible()
    await desc.fill('Made by the browser tests.')
    await desc.press('Enter')
    await expect.poll(() => map('"desc"')).toContain('Made by the browser tests.')
  })

  await step(page, 'change the permission from public to private', async () => {
    expect(map('permission')).toBe('public')
    await page.locator('.mapInfoBox .mapPermission').click()
    await page.locator('.mapPermission .permissionSelect li.private').click()
    await expect.poll(() => map('permission')).toBe('private')
  })

  await step(page, 'reload: name, description and permission are kept', async () => {
    await page.reload()
    await waitForMap(page)
    const active = await page.evaluate(() => window.Metamaps.Active.Map.toJSON())
    expect(active.name).toBe('E2E Test Map')
    expect(active.desc).toContain('Made by the browser tests.')
    expect(active.permission).toBe('private')
  })

  await step(page, 'it shows up in "My maps"', async () => {
    await page.goto('/explore/mine')
    await expect(page.locator('body')).toContainText('E2E Test Map')
  })
})
