const { test, expect, step, sql } = require('../fixtures')

test('1. sign up with an invite code', async ({ as }) => {
  const page = await as('guest')

  await step(page, "open user's invite link, /join?code=qwertyui", async () => {
    await page.goto('/join?code=qwertyui')
    await expect(page.locator('#user_joinedwithcode')).toHaveValue('qwertyui')
  })

  await step(page, 'fill in the sign-up form', async () => {
    await page.fill('#user_name', 'carol')
    await page.fill('#user_email', 'carol@example.com')
    await page.fill('#user_password', 'carols password')
    await page.fill('#user_password_confirmation', 'carols password')
  })

  await step(page, 'submit and land on the home page, signed in as carol', async () => {
    await Promise.all([page.waitForNavigation(), page.click('input[type=submit][value="Sign up!"]')])
    await expect(page).not.toHaveURL(/\/join/)
    await expect.poll(() => page.evaluate(() => {
      const m = window.Metamaps && window.Metamaps.ServerData && window.Metamaps.ServerData.ActiveMapper
      return m && m.name
    })).toBe('carol')
  })

  await step(page, "carol's invite generation is one more than user's", () => {
    const inviter = Number(sql("select coalesce(generation, 0) from users where email = 'user@user.com'"))
    expect(Number(sql("select generation from users where email = 'carol@example.com'"))).toBe(inviter + 1)
  })

  await step(page, 'log out, then log back in as carol', async () => {
    await page.goto('/logout')
    await page.goto('/login')
    await page.fill('#user_email', 'carol@example.com')
    await page.fill('#user_password', 'carols password')
    await Promise.all([page.waitForNavigation(), page.click('input[type=submit][value="Sign in"]')])
    await expect.poll(() => page.evaluate(() => window.Metamaps.ServerData.ActiveMapper &&
      window.Metamaps.ServerData.ActiveMapper.name)).toBe('carol')
    await page.goto('/logout')
  })

  await step(page, 'an invalid invite code is refused', async () => {
    await page.goto('/join?code=notacode')
    await page.fill('#user_name', 'dave')
    await page.fill('#user_email', 'dave@example.com')
    await page.fill('#user_password', 'daves password')
    await page.fill('#user_password_confirmation', 'daves password')
    await page.click('input[type=submit][value="Sign up!"]')
    await expect(page.locator('body')).toContainText('notacode is not valid')
    expect(sql("select count(*) from users where email = 'dave@example.com'")).toBe('0')
  })
})
