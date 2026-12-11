const { test, expect, step, openMap, waitForMap, fitMap, topicNames, synapses, sql } = require('../fixtures')

const filterItem = (page, section, label) =>
  page.locator(`#filter_by_${section} li`).filter({ has: page.locator('p', { hasText: new RegExp(`^${label}$`) }) })

test('13. save a filtered copy of someone else\'s map ("Save To New Map")', async ({ as }) => {
  const bob = await as('bob')
  await step(bob, 'open "Product Roadmap 2027" (map 2, admin\'s; bob can view but not edit)', () => openMap(bob, 2))
  expect((await topicNames(bob)).length).toBe(7)

  await step(bob, 'filter out the "task" metacode, so the copy leaves those topics out', async () => {
    await bob.locator('.sidebarFilterIcon').click()
    await filterItem(bob, 'metacode', 'task').click()
    await expect(filterItem(bob, 'metacode', 'task')).toHaveClass(/toggledOff/)
    await bob.locator('.sidebarFilterIcon').click()
  })

  await step(bob, 'click "Save To New Map", name it and create it', async () => {
    await bob.locator('.sidebarForkIcon').click()
    const form = bob.locator('#fork_map')
    await expect(form).toBeVisible()
    await form.locator('#map_name').fill('Bob\'s roadmap notes')
    await form.locator('#map_desc').fill('My copy, without the tasks.')
    await form.locator('button.submitMap').click()
    await expect(bob.locator('#mapCreatedSuccess')).toBeVisible()
  })

  const fork = sql("select id || ',' || user_id || ',' || coalesce(source_id::text, '') || ',' || permission from maps where name = 'Bob''s roadmap notes'")
  await step(bob, 'the new map is bob\'s, commons, and remembers which map it came from', () => {
    const bobId = sql("select id from users where email = 'bob@example.com'")
    const [, owner, source, permission] = fork.split(',')
    expect(owner).toBe(bobId)
    expect(source).toBe('2')
    expect(permission).toBe('commons')
  })

  await step(bob, '"Go to your new map": it has the 5 topics that passed the filter, and the 1 connection between them', async () => {
    await Promise.all([bob.waitForNavigation(), bob.locator('#mapGo').click()])
    await waitForMap(bob)
    await fitMap(bob)
    expect(bob.url()).toContain(`/maps/${fork.split(',')[0]}`)
    expect(await topicNames(bob)).toEqual([
      'Browser test suite', 'Community solar co-op', 'Is anyone using the API?', 'Metamaps 2027', 'Mobile editing'
    ])
    expect(await synapses(bob)).toEqual([{ desc: 'maybe part of', from: 'Mobile editing', to: 'Metamaps 2027' }])
    expect(await bob.evaluate(() => window.Metamaps.Active.Map.authorizeToEdit(window.Metamaps.Active.Mapper))).toBe(true)
  })

  await step(bob, 'the copy shares the same topics (not duplicates), and the original map is unchanged', () => {
    expect(sql("select count(*) from topics where name = 'Mobile editing'")).toBe('1')
    expect(sql("select count(*) from mappings where map_id = 2 and mappable_type = 'Topic'")).toBe('7')
  })
})
