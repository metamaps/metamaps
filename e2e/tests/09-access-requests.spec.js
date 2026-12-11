const fs = require('fs')
const path = require('path')
const { test, expect, step, waitForMap, sql } = require('../fixtures')

// the dev environment writes mail to files instead of sending it
const mailFile = path.join(__dirname, '..', '..', 'tmp', 'mails', 'bob@example.com')
const mailCount = () => fs.existsSync(mailFile)
  ? (fs.readFileSync(mailFile, 'utf8').match(/^Subject: .*Team Retrospective/gm) || []).length : 0

// open the notification about `who`'s request and click Allow or Decline
async function answerRequest(page, who, button) {
  await expect.poll(async () => {
    await page.goto('/notifications')
    return page.locator('.notification', { hasText: who }).count()
  }, { timeout: 60000 }).toBeGreaterThan(0) // created by the job worker, which can be slow in CI
  await page.locator('.notification', { hasText: who }).first().locator('a').first().click()
  await expect(page.locator('body')).toContainText(`${who} wants to collaborate on map Team Retrospective`)
  await page.locator(`a.button.${button}`).click()
}

test('9. request and approve access to a private map', async ({ as }) => {
  const mailsBefore = mailCount()
  const bob = await as('bob')

  await step(bob, 'open "Team Retrospective" (alice\'s private map): sent to the request-access page', async () => {
    await bob.goto('/maps/4')
    await expect(bob).toHaveURL(/\/maps\/4\/request_access/)
  })
  // the REQUEST ACCESS button itself doesn't work at the moment (test 9b, issue draft 12), so send
  // the same request its click handler would, from bob's signed-in page
  await step(bob, 'request access (the POST the REQUEST ACCESS button makes)', async () => {
    const status = await bob.evaluate(() => fetch('/maps/4/access_request', {
      method: 'POST',
      credentials: 'same-origin',
      headers: {
        'Content-Type': 'application/json',
        Accept: 'application/json',
        'X-CSRF-Token': document.querySelector('meta[name=csrf-token]').content
      }
    }).then(r => r.status))
    expect(status).toBe(200)
    await expect.poll(() => sql(`select count(*) from access_requests r join users u on u.id = r.user_id
                                 where u.name = 'bob' and r.map_id = 4`)).toBe('1')
  })

  const alice = await as('alice')
  await step(alice, "open her notifications and allow bob's request", () => answerRequest(alice, 'bob', 'allow'))
  await expect.poll(() => sql(`select count(*) from user_maps um join users u on u.id = um.user_id
                               where u.name = 'bob' and um.map_id = 4`)).toBe('1')

  await step(alice, "decline user's request", () => answerRequest(alice, 'user', 'decline'))
  await expect.poll(() => sql(`select r.answered || ',' || r.approved from access_requests r join users u on u.id = r.user_id
                               where u.name = 'user' and r.map_id = 4`)).toBe('true,false')

  await step(bob, 'reload map 4: now he can see and edit it', async () => {
    await bob.goto('/maps/4')
    await expect(bob).toHaveURL(/\/maps\/4$/)
    await waitForMap(bob)
    expect(await bob.evaluate(() => window.Metamaps.Active.Map.authorizeToEdit(window.Metamaps.Active.Mapper))).toBe(true)
  })

  const user = await as('user')
  await step(user, 'open map 4: still sent to the request-access page', async () => {
    await user.goto('/maps/4')
    await expect(user).toHaveURL(/\/maps\/4\/request_access/)
  })

  await step(bob, 'an "access approved" email was written for bob', () =>
    expect.poll(mailCount, { timeout: 60000 }).toBeGreaterThan(mailsBefore))
})

// fixme: the button's click handler is lost when the React app re-renders the page (issue draft 12).
// Written to the expected behaviour; remove .fixme once that's fixed.
test.fixme('9b. the REQUEST ACCESS button sends a request', async ({ as }) => {
  const bob = await as('bob')
  await step(bob, 'open map 4 and click REQUEST ACCESS', async () => {
    await bob.goto('/maps/4/request_access')
    await bob.locator('.make_request').click()
    await expect(bob.locator('.make_request')).toHaveText(/requesting|Request Sent/i)
  })
  await expect.poll(() => sql(`select count(*) from access_requests r join users u on u.id = r.user_id
                               where u.name = 'bob' and r.map_id = 4`)).toBe('1')
})
