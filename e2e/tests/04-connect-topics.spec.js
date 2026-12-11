const { test, expect, step, waitForMap, synapses, newMap, addTopic, connectTopics, sql } = require('../fixtures')

test('4. connect two topics', async ({ as }) => {
  const page = await as('user')
  const mapId = await step(page, 'start a new map', () => newMap(page))

  await step(page, 'add two topics', async () => {
    await addTopic(page, 'First idea', -250, 0)
    await addTopic(page, 'Second idea', 200, 0)
  })

  await step(page, 'alt-drag from "First idea" to "Second idea" and label it "leads to"', () =>
    connectTopics(page, 'First idea', 'Second idea', 'leads to'))

  await expect.poll(() => sql(`select count(*) from mappings where map_id = ${mapId} and mappable_type = 'Synapse'`)).toBe('1')

  await step(page, 'reload: the connection is still there', async () => {
    await page.reload()
    await waitForMap(page)
    expect(await synapses(page)).toEqual([{ desc: 'leads to', from: 'First idea', to: 'Second idea' }])
  })

  await step(page, 'it was saved as a from-to connection', () => {
    expect(sql(`select category from synapses where "desc" = 'leads to'`)).toBe('from-to')
  })
})
