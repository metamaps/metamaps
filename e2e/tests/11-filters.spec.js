const { test, expect, step, openMap, visibleTopics, visibleSynapses, topicNames, sql } = require('../fixtures')

const ALL_TOPICS = [
  'Buildings', 'Building retrofit standard', 'Car-free Sundays', 'Community solar co-op', 'Copenhagen 2025 plan',
  'Energy', 'Free transit pilot', 'Grid capacity is limited downtown', 'Heat pump rebates',
  'Protected bike lanes on Main St', 'Reduce city emissions 50% by 2035', 'Transport', 'Who pays for the transit pilot?'
].sort()
const without = (...names) => ALL_TOPICS.filter(n => !names.includes(n))
const filterItem = (page, section, label) =>
  page.locator(`#filter_by_${section} li`).filter({ has: page.locator('p', { hasText: new RegExp(`^${label}$`) }) })

test('11. filter a map by metacode, mapper and connection type', async ({ as }) => {
  const page = await as('user')
  await step(page, 'open "Climate Action Plan" (map 1)', () => openMap(page, 1))
  const mappingsBefore = sql('select count(*) from mappings where map_id = 1')

  await step(page, 'open the filter box: it lists the mappers, metacodes and connection types on this map', async () => {
    await page.locator('.sidebarFilterIcon').click()
    await expect(page.locator('.sidebarFilterBox')).toBeVisible()
    await expect(page.locator('#filter_by_mapper li p')).toHaveText(['user', 'alice'], { useInnerText: true })
    await expect(filterItem(page, 'metacode', 'action')).toBeVisible()
    await expect(filterItem(page, 'synapse', 'part of')).toBeVisible()
    expect(await visibleTopics(page)).toEqual(ALL_TOPICS)
  })

  await step(page, 'turn off the "action" metacode: both Action topics fade out', async () => {
    await filterItem(page, 'metacode', 'action').click()
    await expect(filterItem(page, 'metacode', 'action')).toHaveClass(/toggledOff/)
    await expect.poll(() => visibleTopics(page))
      .toEqual(without('Protected bike lanes on Main St', 'Heat pump rebates'))
  })

  await step(page, 'turn off mapper "alice": the topic she added fades out too', async () => {
    await filterItem(page, 'mapper', 'alice').click()
    await expect.poll(() => visibleTopics(page))
      .toEqual(without('Protected bike lanes on Main St', 'Heat pump rebates', 'Car-free Sundays'))
  })

  await step(page, 'turn off "part of" connections', async () => {
    expect(await visibleSynapses(page)).toContain('part of')
    await filterItem(page, 'synapse', 'part of').click()
    await expect.poll(() => visibleSynapses(page)).not.toContain('part of')
    expect(await visibleSynapses(page)).toContain('contributes to')
  })

  await step(page, 'metacodes NONE hides every topic; ALL brings them back (alice stays off)', async () => {
    await page.locator('#filter_by_metacode .hideAll').click()
    await expect.poll(() => visibleTopics(page)).toEqual([])
    await page.locator('#filter_by_metacode .showAll').click()
    await expect.poll(() => visibleTopics(page)).toEqual(without('Car-free Sundays'))
  })

  await step(page, 'filters only change the view: nothing is removed from the map', async () => {
    expect((await topicNames(page)).length).toBe(ALL_TOPICS.length)
    expect(sql('select count(*) from mappings where map_id = 1')).toBe(mappingsBefore)
  })

  await step(page, 'reload: filters are not remembered, everything shows again', async () => {
    await openMap(page, 1)
    expect(await visibleTopics(page)).toEqual(ALL_TOPICS)
  })
})
