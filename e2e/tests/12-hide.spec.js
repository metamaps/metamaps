const { test, expect, step, openMap, selectTopic, visibleTopics, visibleSynapses, topicNames, sql } = require('../fixtures')

const mappingCount = (map, name) => sql(
  `select count(*) from mappings m join topics t on t.id = m.mappable_id
   where m.mappable_type = 'Topic' and m.map_id = ${map} and t.name = '${name}'`)

test('12. hide topics with Ctrl+H (only for you, until you reload)', async ({ as }) => {
  const page = await as('user')
  await step(page, 'open "Climate Action Plan" (map 1)', () => openMap(page, 1))

  const partOf = async () => (await visibleSynapses(page)).filter(d => d === 'part of').length
  const partOfBefore = await partOf()
  await step(page, 'select "Heat pump rebates" and press Ctrl+H', async () => {
    await selectTopic(page, 'Heat pump rebates')
    await page.keyboard.press('Control+h')
    await expect.poll(() => visibleTopics(page)).not.toContain('Heat pump rebates')
  })

  await step(page, 'its connection goes with it, but the topic is still on the map', async () => {
    // its one connection ("part of" Buildings) disappears; the other "part of" connections stay
    await expect.poll(partOf).toBe(partOfBefore - 1)
    expect(await topicNames(page)).toContain('Heat pump rebates')
    expect(mappingCount(1, 'Heat pump rebates')).toBe('1')
    expect(sql("select count(*) from topics where name = 'Heat pump rebates'")).toBe('1')
  })

  const alice = await as('alice')
  await step(alice, 'alice opens the same map: she still sees "Heat pump rebates"', async () => {
    await openMap(alice, 1)
    expect(await visibleTopics(alice)).toContain('Heat pump rebates')
  })

  await step(page, 'user reloads: the hidden topic is back', async () => {
    await openMap(page, 1)
    expect(await visibleTopics(page)).toContain('Heat pump rebates')
  })

  const bob = await as('bob')
  await step(bob, 'bob can\'t edit "Product Roadmap 2027" (map 2), but can still hide topics on it', async () => {
    await openMap(bob, 2)
    expect(await bob.evaluate(() => window.Metamaps.Active.Map.authorizeToEdit(window.Metamaps.Active.Mapper))).toBe(false)
    await selectTopic(bob, 'Mobile editing')
    await bob.keyboard.press('Control+h')
    await expect.poll(() => visibleTopics(bob)).not.toContain('Mobile editing')
    expect(mappingCount(2, 'Mobile editing')).toBe('1')
  })
})
