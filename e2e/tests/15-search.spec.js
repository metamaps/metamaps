const { test, expect, step, openMap, newMap, waitForMap, topicNames, sql } = require('../fixtures')

async function search(page, text) {
  const field = page.locator('input.sidebarSearchField.tt-input')
  await field.click()
  await field.fill('')
  await field.pressSequentially(text, { delay: 60 })
}
const results = (page, set) => page.locator(`.tt-dataset-${set} .tt-suggestion .resultTitle`)
const result = (page, set, title) => page.locator(`.tt-dataset-${set} .tt-suggestion`)
  .filter({ has: page.locator('.resultTitle', { hasText: new RegExp(`^${title.replace(/[?()]/g, '\\$&')}$`) }) })

test('15. the search bar', async ({ as }) => {
  const user = await as('user')
  await step(user, 'open map 1', () => openMap(user, 1))

  await step(user, 'type "transit": matching topics are listed', async () => {
    await search(user, 'transit')
    await expect.poll(() => results(user, 'topics').allInnerTexts())
      .toEqual(expect.arrayContaining(['Free transit pilot', 'Who pays for the transit pilot?']))
  })

  await step(user, 'click "Who pays for the transit pilot?": its topic page opens', async () => {
    await result(user, 'topics', 'Who pays for the transit pilot?').click()
    const id = sql("select id from topics where name = 'Who pays for the transit pilot?'")
    await expect(user).toHaveURL(new RegExp(`/topics/${id}$`))
    await expect.poll(() => user.evaluate(() => window.Metamaps.Active.Topic && window.Metamaps.Active.Topic.get('name')))
      .toBe('Who pays for the transit pilot?')
  })

  await step(user, 'search "roadmap" and click the map: it opens', async () => {
    await search(user, 'roadmap')
    await result(user, 'maps', 'Product Roadmap 2027').click()
    await expect(user).toHaveURL(/\/maps\/2$/)
    await waitForMap(user)
    expect(await topicNames(user)).toContain('Metamaps 2027')
  })

  await step(user, 'search "alice" and click her: her profile of maps opens', async () => {
    await search(user, 'alice')
    await result(user, 'mappers', 'alice').click()
    const alice = sql("select id from users where email = 'alice@example.com'")
    await expect(user).toHaveURL(new RegExp(`/explore/mapper/${alice}$`))
  })

  await step(user, 'user finds their own private topic "Reading list"', async () => {
    await search(user, 'reading')
    await expect(result(user, 'topics', 'Reading list')).toBeVisible()
  })

  const bob = await as('bob')
  await step(bob, 'bob searches "reading": the private topic is not in his results', async () => {
    await bob.goto('/')
    await search(bob, 'reading')
    await expect(bob.locator('.tt-dataset-topics .resultnoresult')).toBeVisible()
    await expect(result(bob, 'topics', 'Reading list')).toHaveCount(0)
  })

  await step(user, 'user starts a new map and searches "heat pump"', async () => {
    await newMap(user)
    await search(user, 'heat pump')
    await expect(result(user, 'topics', 'Heat pump rebates')).toBeVisible()
  })
  await step(user, 'current behaviour (issue draft 16): the "add to map" button stays hidden on a map you can edit', async () => {
    expect(await user.evaluate(() => window.Metamaps.Active.Map.authorizeToEdit(window.Metamaps.Active.Mapper))).toBe(true)
    await result(user, 'topics', 'Heat pump rebates').hover()
    await expect(result(user, 'topics', 'Heat pump rebates').locator('button.addToMap')).toBeHidden()
  })
})

// fixme: the button only shows under .wrapper.canEditMap, which nothing sets when a map loads (issue draft 16).
// Written to the expected behaviour; remove .fixme once that's fixed.
test.fixme('15b. "add to map" from search results puts an existing topic on your map', async ({ as }) => {
  const user = await as('user')
  const mapId = await step(user, 'user starts a new map', () => newMap(user))
  await step(user, 'search "heat pump" and click "add to map" on the result', async () => {
    await search(user, 'heat pump')
    await result(user, 'topics', 'Heat pump rebates').hover()
    await result(user, 'topics', 'Heat pump rebates').locator('button.addToMap').click()
    await expect.poll(() => topicNames(user)).toEqual(['Heat pump rebates'])
    await expect.poll(() => sql(
      `select count(*) from mappings m join topics t on t.id = m.mappable_id
       where m.map_id = ${mapId} and m.mappable_type = 'Topic' and t.name = 'Heat pump rebates'`)).toBe('1')
    // it's the existing topic, not a copy
    expect(sql("select count(*) from topics where name = 'Heat pump rebates'")).toBe('1')
  })
})
