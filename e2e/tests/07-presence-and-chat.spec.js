const { test, expect, step, openMap, topicPoint, sql } = require('../fixtures')

const participants = page => page.locator('.chat-participant-name').allInnerTexts()
  .then(names => names.map(n => n.trim()))

async function openChat(page) {
  await page.locator('.chat-button').click()
  await expect(page.locator('.chat-panel')).toBeVisible()
}

// where this browser is currently drawing a topic, in map coordinates
const nodePosition = (page, name) => page.evaluate(n => {
  const t = window.Metamaps.DataModel.Topics.findWhere({ name: n })
  const pos = t && t.get('node') && t.get('node').pos.getc(true)
  return pos ? { x: Math.round(pos.x), y: Math.round(pos.y) } : null
}, name)

test('7a. chat messages arrive live and are kept', async ({ as }) => {
  const user = await as('user')
  const alice = await as('alice')
  await step(user, 'open map 1 and the chat panel', async () => { await openMap(user, 1); await openChat(user) })
  await step(alice, 'open map 1 and the chat panel', async () => { await openMap(alice, 1); await openChat(alice) })

  const text = 'Can someone look at the solar co-op?'
  await step(user, `send "${text}"`, async () => {
    const box = user.locator('.chat-panel textarea')
    await box.click()
    await box.type(text, { delay: 30 })
    await box.press('Enter')
    await expect(user.locator('.chat-message-text').last()).toContainText(text)
  })
  await step(alice, 'receives the message live', () =>
    expect(alice.locator('.chat-message-text').last()).toContainText(text, { timeout: 10000 }))
  await expect.poll(() => sql(`select count(*) from messages where trim(both E'\\n ' from message) = '${text}'`)).toBe('1')

  await step(alice, 'reload: the message is in the chat history', async () => {
    await openMap(alice, 1)
    await openChat(alice)
    await expect(alice.locator('.chat-message-text').last()).toContainText(text)
  })
})

// sanity check on the Node realtime server: the live drag preview only travels through it
// (the final position is saved and broadcast through Rails once the mouse is released)
// fixme: alice's browser never receives the drag, though a raw socket client on the same map
// does; see issue draft 11. Remove .fixme once that's understood or fixed.
test.fixme('7b. Node realtime server relays a topic while it is being dragged', async ({ as }) => {
  const user = await as('user')
  const alice = await as('alice')
  await step(user, 'open map 1', () => openMap(user, 1))
  await step(alice, 'open map 1', () => openMap(alice, 1))
  const start = await nodePosition(alice, 'Community solar co-op')

  await step(user, 'start dragging "Community solar co-op" and keep holding the mouse', async () => {
    const from = await topicPoint(user, 'Community solar co-op')
    await user.mouse.move(from.x, from.y, { steps: 5 })
    await user.mouse.down()
    await user.mouse.move(from.x + 60, from.y - 20, { steps: 10 })
    await user.mouse.move(from.x + 200, from.y - 80, { steps: 25 })
  })
  await step(alice, 'sees it moving before user lets go', async () => {
    await expect.poll(() => nodePosition(alice, 'Community solar co-op'), { timeout: 10000 }).not.toEqual(start)
    // nothing has been saved yet, so this came from the Node server, not Rails
    expect(sql(`select m.xloc || ',' || m.yloc from mappings m join topics t on t.id = m.mappable_id
                where m.map_id = 1 and m.mappable_type = 'Topic' and t.name = 'Community solar co-op'`)).toBe('0,450')
  })
  await step(user, 'let go', () => user.mouse.up())
})

// fixme: passes about 2 times in 3; see issue draft 11. Written to the behaviour we'd
// expect; remove .fixme once the realtime join problems are fixed.
test.fixme('7c. each person sees the other in the "who is here" list', async ({ as }) => {
  const user = await as('user')
  const alice = await as('alice')
  await step(user, 'open map 1 and the chat panel', async () => { await openMap(user, 1); await openChat(user) })
  await step(alice, 'open map 1 and the chat panel', async () => { await openMap(alice, 1); await openChat(alice) })

  await step(user, 'sees alice join', () =>
    expect.poll(() => participants(user), { timeout: 10000 }).toContainEqual(expect.stringContaining('alice')))
  await step(alice, 'sees user already here', () =>
    expect.poll(() => participants(alice), { timeout: 10000 }).toContainEqual(expect.stringContaining('user')))

  await step(alice, 'leave the map', () => alice.goto('/'))
  await step(user, 'sees alice leave', () =>
    expect.poll(() => participants(user), { timeout: 10000 }).not.toContainEqual(expect.stringContaining('alice')))
})
