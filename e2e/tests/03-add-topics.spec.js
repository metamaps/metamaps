const { test, expect, step, waitForMap, topicNames, topicMapCoords, emptyCanvasPoint, sql } = require('../fixtures')

test('3. add topics on the canvas', async ({ as }) => {
  const page = await as('user')

  await step(page, 'start a new map', async () => {
    await page.goto('/maps/new')
    await expect(page).toHaveURL(/\/maps\/\d+\?new/)
    await waitForMap(page)
  })
  const mapId = Number(page.url().match(/maps\/(\d+)/)[1])

  for (const [name, dx, dy] of [['First idea', -200, -80], ['Second idea', 150, 80]]) {
    await step(page, `double-click the canvas and add "${name}"`, async () => {
      const spot = await emptyCanvasPoint(page, dx, dy)
      await page.mouse.move(spot.x, spot.y, { steps: 10 })
      await page.mouse.dblclick(spot.x, spot.y)
      await expect(page.locator('#topic_name')).toBeVisible()
      await expect(page.locator('#topic_name')).toBeFocused()
      await page.keyboard.type(name, { delay: 40 })
      await page.keyboard.press('Enter')
      await expect.poll(() => topicNames(page)).toContain(name)
    })
  }

  // wait for both topics (and their mappings) to be saved before reloading
  await expect.poll(() => sql(`select count(*) from mappings where map_id = ${mapId} and mappable_type = 'Topic'`)).toBe('2')

  await step(page, 'reload: both topics are still there', async () => {
    await page.reload()
    await waitForMap(page)
    expect(await topicNames(page)).toEqual(['First idea', 'Second idea'])
  })

  await step(page, 'they were placed roughly where they were double-clicked', async () => {
    const first = await topicMapCoords(page, 'First idea')
    const second = await topicMapCoords(page, 'Second idea')
    expect(first.x).toBeLessThan(second.x)
    expect(first.y).toBeLessThan(second.y)
  })

  await step(page, 'each got a topic type (metacode)', async () => {
    expect(sql(`select count(*) from topics where name in ('First idea', 'Second idea') and metacode_id is not null`)).toBe('2')
  })
})
