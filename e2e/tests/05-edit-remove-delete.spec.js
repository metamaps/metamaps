const { test, expect, step, openMap, waitForMap, fitMap, topicNames, topicPoint, drag, sql, selectTopic } = require('../fixtures')

const mappingOf = (map, name) =>
  `select m.xloc || ',' || m.yloc from mappings m join topics t on t.id = m.mappable_id
   where m.mappable_type = 'Topic' and m.map_id = ${map} and t.name = '${name}'`
const topicCount = name => sql(`select count(*) from topics where name = '${name}'`)
const synapseMappingsFor = (map, name) => sql(
  `select count(*) from mappings m join synapses s on s.id = m.mappable_id join topics t on t.id in (s.topic1_id, s.topic2_id)
   where m.mappable_type = 'Synapse' and m.map_id = ${map} and t.name = '${name}'`)


test('5. move, rename, remove and delete topics', async ({ as }) => {
  const page = await as('user')
  page.on('dialog', dialog => dialog.accept())
  await step(page, 'open "Climate Action Plan" (map 1)', () => openMap(page, 1))

  await step(page, 'drag "Free transit pilot" to a new spot', async () => {
    const before = sql(mappingOf(1, 'Free transit pilot'))
    const from = await topicPoint(page, 'Free transit pilot')
    await drag(page, from, { x: from.x + 140, y: from.y + 90 })
    await expect.poll(() => sql(mappingOf(1, 'Free transit pilot'))).not.toBe(before)
  })
  const moved = sql(mappingOf(1, 'Free transit pilot'))

  await step(page, 'reload: it stays where it was dropped', async () => {
    await page.reload()
    await waitForMap(page)
    const coords = await page.evaluate(() => {
      const M = window.Metamaps
      const t = M.DataModel.Topics.findWhere({ name: 'Free transit pilot' })
      const m = M.DataModel.Mappings.findWhere({ mappable_type: 'Topic', mappable_id: t.id })
      return `${m.get('xloc')},${m.get('yloc')}`
    })
    expect(coords).toBe(moved)
    await fitMap(page)
  })

  await step(page, 'open its topic card and rename it to "Fare-free transit pilot"', async () => {
    const p = await topicPoint(page, 'Free transit pilot')
    await page.mouse.move(p.x, p.y, { steps: 10 })
    await page.mouse.dblclick(p.x, p.y)
    const title = page.locator('.CardOnGraph .titleWrapper')
    await expect(title).toBeVisible()
    await title.click()
    const box = page.locator('.CardOnGraph textarea.riek-editing')
    await expect(box).toBeVisible()
    await box.fill('Fare-free transit pilot')
    await box.press('Enter')
    await expect.poll(() => topicCount('Fare-free transit pilot')).toBe('1')
    await page.keyboard.press('Escape')
  })

  await step(page, 'reload: the new name is kept', async () => {
    await page.reload()
    await waitForMap(page)
    await fitMap(page)
    expect(await topicNames(page)).toContain('Fare-free transit pilot')
  })

  const connectionsBefore = synapseMappingsFor(1, 'Heat pump rebates')
  await step(page, 'select "Heat pump rebates" and press Ctrl+M (remove from this map)', async () => {
    await selectTopic(page, 'Heat pump rebates')
    await page.keyboard.press('Control+m')
    await expect.poll(() => topicNames(page)).not.toContain('Heat pump rebates')
    await expect.poll(() => sql(mappingOf(1, 'Heat pump rebates'))).toBe('')
  })
  await step(page, 'removed: the topic still exists, it is just off this map', () => {
    expect(topicCount('Heat pump rebates')).toBe('1')
    // current behaviour (see issue draft 04): the removed topic's connection disappears from
    // the screen but its mapping stays on the map in the database
    expect(connectionsBefore).toBe('1')
    expect(synapseMappingsFor(1, 'Heat pump rebates')).toBe('1')
  })

  await step(page, 'select "Copenhagen 2025 plan" and press Ctrl+D (delete everywhere)', async () => {
    await selectTopic(page, 'Copenhagen 2025 plan')
    await page.keyboard.press('Control+d')
    await expect.poll(() => topicNames(page)).not.toContain('Copenhagen 2025 plan')
    await expect.poll(() => topicCount('Copenhagen 2025 plan')).toBe('0')
    // deleting does take its connections with it
    expect(sql(`select count(*) from synapses where "desc" = 'inspired by'`)).toBe('0')
  })

  await step(page, 'select "Who pays for the transit pilot?" and press Delete (same as remove)', async () => {
    await selectTopic(page, 'Who pays for the transit pilot?')
    await page.keyboard.press('Delete')
    await expect.poll(() => sql(mappingOf(1, 'Who pays for the transit pilot?'))).toBe('')
    expect(topicCount('Who pays for the transit pilot?')).toBe('1')
  })
})
