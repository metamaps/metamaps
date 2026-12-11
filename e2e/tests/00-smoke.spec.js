const { test, expect, step, openMap, topicNames } = require('../fixtures')

test('smoke: user can log in and open a map', async ({ as }) => {
  const page = await as('user')
  await step(page, 'open map 1', () => openMap(page, 1))
  const names = await topicNames(page)
  expect(names).toContain('Transport')
  expect(names.length).toBe(13)
})
