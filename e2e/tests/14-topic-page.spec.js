const { test, expect, step, topicNames, synapses, sql } = require('../fixtures')

const topicId = name => sql(`select id from topics where name = '${name}'`)

// the topic page draws the topic and everything connected to it, from every map the viewer can see
async function openTopic(page, id) {
  await page.goto(`/topics/${id}`)
  await page.waitForFunction(id => {
    const M = window.Metamaps
    return M && M.Active && M.Active.Topic && M.Active.Topic.id === id &&
      M.Visualize && M.Visualize.mGraph && !M.Visualize.mGraph.busy
  }, Number(id), { timeout: 60 * 1000 })
  await page.waitForTimeout(1000)
}

test('14. topic pages', async ({ as }) => {
  const guest = await as('guest')
  await step(guest, 'logged out: open the topic page for "Community solar co-op"', () =>
    openTopic(guest, topicId('Community solar co-op')))
  await step(guest, 'it shows the topic and the topics connected to it', async () => {
    await expect(guest).toHaveTitle('Community solar co-op | Metamaps')
    expect(await topicNames(guest)).toEqual(['Community solar co-op', 'Energy', 'Grid capacity is limited downtown'])
    expect(await synapses(guest)).toEqual(expect.arrayContaining([
      { desc: 'part of', from: 'Community solar co-op', to: 'Energy' },
      { desc: 'blocks', from: 'Grid capacity is limited downtown', to: 'Community solar co-op' }
    ]))
  })

  await step(guest, 'logged out: a private topic sends you to sign in', async () => {
    await guest.goto(`/topics/${topicId('Reading list')}`)
    await expect(guest).toHaveURL(/\/login/)
  })

  const bob = await as('bob')
  await step(bob, 'bob: user\'s private topic "Reading list" sends him back to the home page', async () => {
    await bob.goto(`/topics/${topicId('Reading list')}`)
    await expect(bob).toHaveURL(/127\.0\.0\.1:\d+\/$/)
  })

  const user = await as('user')
  await step(user, 'user (its owner) sees "Reading list" and what it connects to', async () => {
    await openTopic(user, topicId('Reading list'))
    expect(await topicNames(user)).toEqual(['Reading list', 'Thinking in Systems'])
  })
})
