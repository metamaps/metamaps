const { test, expect, step, newMap, waitForMap, topicNames, synapses, sql } = require('../fixtures')

const CSV = `Topics
Id,Name,Metacode,X,Y
1,Ocean cleanup,Project,-250,0
2,Plastic bag ban,Action,0,-150
3,Fewer microplastics,Aim,250,0

Synapses
Topic1,Topic2,Desc,Category
1,3,reduces,from-to
2,3,reduces,from-to
`

test('10. import and export', async ({ as }) => {
  const page = await as('user')
  page.on('dialog', dialog => dialog.accept()) // "Are you sure you want to create 3 new topics..."
  const mapId = await step(page, 'start a new map', () => newMap(page))

  await step(page, 'paste CSV with 3 topics and 2 connections onto the canvas', async () => {
    await page.locator('#infovis-canvas').click({ position: { x: 300, y: 300 } })
    await page.evaluate(text => {
      const data = new DataTransfer()
      data.setData('text/plain', text)
      document.body.dispatchEvent(new ClipboardEvent('paste', { clipboardData: data, bubbles: true }))
    }, CSV)
    await expect.poll(() => topicNames(page)).toEqual(['Fewer microplastics', 'Ocean cleanup', 'Plastic bag ban'])
    await expect.poll(async () => (await synapses(page)).length).toBe(2)
  })
  await expect.poll(() => sql(`select count(*) from mappings where map_id = ${mapId}`), { timeout: 20000 }).toBe('5')

  await step(page, 'reload: all 3 topics and 2 connections are kept', async () => {
    await page.reload()
    await waitForMap(page)
    expect(await topicNames(page)).toEqual(['Fewer microplastics', 'Ocean cleanup', 'Plastic bag ban'])
    expect(await synapses(page)).toEqual(expect.arrayContaining([
      { desc: 'reduces', from: 'Ocean cleanup', to: 'Fewer microplastics' },
      { desc: 'reduces', from: 'Plastic bag ban', to: 'Fewer microplastics' }
    ]))
  })

  await step(page, 'open the import/export dialog', async () => {
    await page.locator('.importDialog').click()
    await expect(page.locator('.export-csv')).toBeVisible()
    // export calls window.open('/maps/:id/export.<format>'); CSV then downloads in that tab, so
    // record the URL the app opens and fetch it ourselves (same session cookies)
    await page.evaluate(() => { window.open = url => { window.__exportUrl = url } })
  })

  for (const format of ['csv', 'json']) {
    await step(page, `export as ${format.toUpperCase()}`, async () => {
      await page.locator(`.export-${format}`).click()
      const url = await page.evaluate(() => window.__exportUrl)
      expect(url).toBe(`/maps/${mapId}/export.${format}`)
      const response = await page.request.get(url)
      expect(response.ok()).toBe(true)
      const body = await response.text()
      for (const name of ['Ocean cleanup', 'Plastic bag ban', 'Fewer microplastics']) expect(body).toContain(name)
      expect(body).toContain('reduces')
    })
  }
})
