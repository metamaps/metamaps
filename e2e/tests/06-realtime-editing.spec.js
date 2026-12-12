const { test, expect, step, openMap, topicNames, topicPoint, drag, addTopic, sql, selectTopic } = require('../fixtures')

const coordsIn = (page, name) => page.evaluate(n => {
  const M = window.Metamaps
  const t = M.DataModel.Topics.findWhere({ name: n })
  const m = t && M.DataModel.Mappings.findWhere({ mappable_type: 'Topic', mappable_id: t.id })
  return m ? `${m.get('xloc')},${m.get('yloc')}` : null
}, name)

test('6. realtime editing between two people', async ({ as }) => {
  const user = await as('user')
  const alice = await as('alice')
  // both on "Climate Action Plan", a commons map either of them can edit
  await step(user, 'open map 1', () => openMap(user, 1))
  await step(alice, 'open map 1', () => openMap(alice, 1))

  await step(alice, 'add "Car-free Saturdays"', () => addTopic(alice, 'Car-free Saturdays', 180, 120))
  await step(user, 'sees "Car-free Saturdays" appear without reloading', () =>
    expect.poll(() => topicNames(user), { timeout: 10000 }).toContain('Car-free Saturdays'))

  await step(user, 'drag "Energy" somewhere else', async () => {
    const from = await topicPoint(user, 'Energy')
    await drag(user, from, { x: from.x - 160, y: from.y + 40 })
  })
  const energyInDb = () => sql(`select m.xloc || ',' || m.yloc from mappings m join topics t on t.id = m.mappable_id
                                where m.map_id = 1 and m.mappable_type = 'Topic' and t.name = 'Energy'`)
  // the seed puts Energy at 0,250; wait for the move to be saved
  await expect.poll(energyInDb).not.toBe('0,250')
  await step(alice, 'sees "Energy" move to the same spot', () =>
    expect.poll(() => coordsIn(alice, 'Energy'), { timeout: 10000 }).toBe(energyInDb()))

  await step(alice, 'rename "Transport" to "Transportation" on its topic card', async () => {
    const p = await topicPoint(alice, 'Transport')
    await alice.mouse.move(p.x, p.y, { steps: 10 })
    await alice.mouse.dblclick(p.x, p.y)
    const title = alice.locator('.CardOnGraph .titleWrapper')
    await expect(title).toBeVisible()
    // the inline editor sometimes closes between typing and Enter when the card
    // re-renders (seen about 1 run in 10 in CI), so retry the edit until it's saved
    await expect(async () => {
      await title.click()
      const box = alice.locator('.CardOnGraph textarea.riek-editing')
      await expect(box).toBeVisible({ timeout: 2000 })
      await box.fill('Transportation')
      await box.press('Enter', { timeout: 2000 })
      expect(await sql("select count(*) from topics where name = 'Transportation'")).toBe('1')
    }).toPass({ timeout: 30000 })
    await alice.keyboard.press('Escape')
  })
  await step(user, 'sees the new name "Transportation"', () =>
    expect.poll(() => topicNames(user), { timeout: 10000 }).toContain('Transportation'))

  await step(user, 'remove "Buildings" from the map (Ctrl+M)', async () => {
    await selectTopic(user, 'Buildings')
    await user.keyboard.press('Control+m')
    await expect.poll(() => topicNames(user)).not.toContain('Buildings')
  })
  await step(alice, 'sees "Buildings" disappear', () =>
    expect.poll(() => topicNames(alice), { timeout: 10000 }).not.toContain('Buildings'))
})
