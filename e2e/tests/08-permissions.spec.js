const { test, expect, step, openMap, addTopic, emptyCanvasPoint, topicNames, sql } = require('../fixtures')

const canEdit = page => page.evaluate(() => window.Metamaps.Active.Map.authorizeToEdit(window.Metamaps.Active.Mapper))

// double-click empty canvas; returns whether the new-topic box opened
async function tryToAddTopic(page) {
  const spot = await emptyCanvasPoint(page, 0, 120)
  await page.mouse.move(spot.x, spot.y, { steps: 10 })
  await page.mouse.dblclick(spot.x, spot.y)
  await page.waitForTimeout(1000)
  return page.locator('#topic_name').isVisible()
}

test('8. who can edit what', async ({ as }) => {
  const bob = await as('bob')
  await step(bob, 'open "Product Roadmap 2027" (public, admin\'s; bob is not a collaborator)', () => openMap(bob, 2))
  await step(bob, 'can see it, but not edit it', async () => {
    expect((await topicNames(bob)).length).toBe(7)
    expect(await canEdit(bob)).toBe(false)
    expect(await tryToAddTopic(bob)).toBe(false)
  })

  const user = await as('user')
  await step(user, 'open map 2, where user is a collaborator', () => openMap(user, 2))
  await step(user, 'can add a topic', async () => {
    expect(await canEdit(user)).toBe(true)
    await addTopic(user, 'Collaborator idea', 0, 150)
    await expect.poll(() => sql("select count(*) from topics where name = 'Collaborator idea'")).toBe('1')
  })

  const guest = await as('guest')
  await step(guest, 'logged out: open map 1 (commons)', () => openMap(guest, 1))
  await step(guest, 'can see it, but not edit it', async () => {
    expect((await topicNames(guest)).length).toBe(13)
    expect(await canEdit(guest)).toBe(false)
    expect(await tryToAddTopic(guest)).toBe(false)
  })
  await step(guest, 'logged out: open map 3 (private): sent to the login page', async () => {
    await guest.goto('/maps/3')
    await expect(guest).toHaveURL(/\/login/)
  })

  await step(bob, "open map 3 (user's private map): sent to the request-access page", async () => {
    await bob.goto('/maps/3')
    await expect(bob).toHaveURL(/\/maps\/3\/request_access/)
    await expect(bob.locator('.make_request')).toBeVisible()
  })
})
