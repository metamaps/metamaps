// Shared fixtures and helpers for the Metamaps browser tests.
//
// - the database is reset to the e2e seed before every test
// - `as('alice')` gives a signed-in page for one of the seed users, in its own browser context
//   with its own video, trace and on-screen cursor + caption (so the videos are easy to follow)
// - the map is drawn on a <canvas>, so map helpers read and drive window.Metamaps instead of the DOM

const path = require('path')
const { execFileSync } = require('child_process')
const base = require('@playwright/test')
const { expect } = base

const PASSWORD = 'toolsplusconsciousness'
const USERS = {
  user: 'user@user.com',
  admin: 'admin@admin.com',
  alice: 'alice@example.com',
  bob: 'bob@example.com'
}
// distinct cursor colours so two users are easy to tell apart in side-by-side videos
const COLOURS = { user: '#e53935', admin: '#8e24aa', alice: '#1e88e5', bob: '#43a047', guest: '#757575' }

// draws a visible cursor and a caption bar; Playwright's videos don't show the mouse
function overlayScript({ label, colour }) {
  const install = () => {
    if (document.getElementById('__e2e_cursor')) return
    const cursor = document.createElement('div')
    cursor.id = '__e2e_cursor'
    Object.assign(cursor.style, {
      position: 'fixed', left: '-50px', top: '-50px', width: '18px', height: '18px', borderRadius: '50%',
      background: colour, opacity: '0.75', border: '2px solid white', boxShadow: '0 0 4px rgba(0,0,0,.6)',
      transform: 'translate(-50%, -50%)', pointerEvents: 'none', zIndex: '2147483647', transition: 'width .1s, height .1s'
    })
    const caption = document.createElement('div')
    caption.id = '__e2e_caption'
    Object.assign(caption.style, {
      position: 'fixed', left: '50%', bottom: '12px', transform: 'translateX(-50%)', maxWidth: '90%',
      background: 'rgba(0,0,0,.8)', color: 'white', font: '15px/1.3 -apple-system, sans-serif',
      padding: '6px 14px', borderRadius: '6px', borderLeft: `6px solid ${colour}`,
      pointerEvents: 'none', zIndex: '2147483647', whiteSpace: 'nowrap', overflow: 'hidden', textOverflow: 'ellipsis'
    })
    document.documentElement.appendChild(cursor)
    document.documentElement.appendChild(caption)
    const move = e => { cursor.style.left = e.clientX + 'px'; cursor.style.top = e.clientY + 'px' }
    document.addEventListener('mousemove', move, true)
    document.addEventListener('mousedown', e => { move(e); cursor.style.width = cursor.style.height = '26px' }, true)
    document.addEventListener('mouseup', () => { cursor.style.width = cursor.style.height = '18px' }, true)
    window.__e2eCaption = text => {
      sessionStorage.setItem('__e2eCaption', text)
      caption.textContent = `${label}: ${text}`
    }
    window.__e2eCaption(sessionStorage.getItem('__e2eCaption') || 'page loaded')
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', install)
  else install()
}

const test = base.test.extend({
  // reset before every test, so tests can't affect each other
  resetDb: [async ({}, use) => {
    execFileSync(path.join(__dirname, 'scripts', 'reset-db.sh'), { stdio: 'inherit' })
    await use()
  }, { auto: true }],

  // as('alice') -> a page signed in as alice; as('guest') -> a logged-out page
  as: async ({ browser, baseURL }, use, testInfo) => {
    const sessions = []
    const open = async name => {
      const videoDir = testInfo.outputPath(`video-${name}`)
      const context = await browser.newContext({
        baseURL,
        viewport: { width: 1280, height: 800 },
        recordVideo: { dir: videoDir, size: { width: 1280, height: 800 } },
        acceptDownloads: true
      })
      // (trace: 'on' in the config already traces every context, including this one)
      await context.addInitScript(overlayScript, { label: name, colour: COLOURS[name] || '#000' })
      const page = await context.newPage()
      const errors = []
      page.on('pageerror', err => errors.push(err.stack || err.message))
      sessions.push({ name, context, page, videoDir, errors })
      if (name !== 'guest') await login(page, name)
      return page
    }
    await use(open)
    // attach each user's video to the report, labelled by user
    for (const s of sessions) {
      const video = s.page.video()
      await s.context.close()
      if (video) await testInfo.attach(`video (${s.name})`, { path: await video.path(), contentType: 'video/webm' })
      if (s.errors.length) {
        await testInfo.attach(`page errors (${s.name})`, { body: s.errors.join('\n'), contentType: 'text/plain' })
      }
    }
  }
})

// show what's happening in the video, and as a step in the report
async function step(page, text, fn) {
  return test.step(text, async () => {
    await page.evaluate(t => window.__e2eCaption && window.__e2eCaption(t), text).catch(() => {})
    return fn ? fn() : undefined
  })
}

async function login(page, name) {
  await page.goto('/login')
  await step(page, `log in as ${name}`)
  await page.fill('#user_email', USERS[name])
  await page.fill('#user_password', PASSWORD)
  await Promise.all([page.waitForNavigation(), page.click('input[type=submit][value="Sign in"]')])
  await expect(page).not.toHaveURL(/\/login/)
}

async function openMap(page, id) {
  await page.goto(`/maps/${id}`)
  await waitForMap(page)
  await fitMap(page)
}

// zoom so every topic is on screen (the same as Ctrl+E in the app)
async function fitMap(page) {
  await page.evaluate(() => {
    const M = window.Metamaps
    if (M.DataModel.Topics.length) M.JIT.zoomExtents(null, M.Visualize.mGraph.canvas)
  })
  await page.waitForTimeout(800)
}

// the map is ready once the graph exists and its layout animation has finished
async function waitForMap(page) {
  await page.waitForFunction(() => {
    const M = window.Metamaps
    return M && M.Active && M.Active.Map && M.Visualize && M.Visualize.mGraph &&
      M.DataModel && M.DataModel.Topics && !M.Visualize.mGraph.busy
  }, null, { timeout: 60 * 1000 })
  await page.waitForTimeout(1000)
}

// topic names currently in this browser's data model for the open map
async function topicNames(page) {
  return page.evaluate(() => window.Metamaps.DataModel.Topics.map(t => t.get('name')).sort())
}

async function synapses(page) {
  return page.evaluate(() => window.Metamaps.DataModel.Synapses.map(s => ({
    desc: s.get('desc'),
    from: s.getTopic1() && s.getTopic1().get('name'),
    to: s.getTopic2() && s.getTopic2().get('name')
  })))
}

// page pixel position of a topic on the canvas, by name
async function topicPoint(page, name) {
  const point = await page.evaluate(name => {
    const M = window.Metamaps
    const graph = M.Visualize.mGraph
    let found = null
    graph.graph.eachNode(node => {
      const topic = node.getData('topic')
      if (topic && topic.get('name') === name) found = node
    })
    if (!found) return null
    return M.Util.coordsToPixels(graph, found.pos.getc(true))
  }, name)
  if (!point) throw new Error(`topic "${name}" is not on the canvas`)
  return point
}

// map coordinates (xloc/yloc) of a topic's mapping on the open map
async function topicMapCoords(page, name) {
  return page.evaluate(name => {
    const M = window.Metamaps
    const topic = M.DataModel.Topics.findWhere({ name })
    const mapping = topic && M.DataModel.Mappings.findWhere({ mappable_type: 'Topic', mappable_id: topic.id })
    return mapping ? { x: mapping.get('xloc'), y: mapping.get('yloc') } : null
  }, name)
}

// an empty spot on the canvas: right of centre, clear of the info box and side panels
async function emptyCanvasPoint(page, dx = 0, dy = 0) {
  const box = await page.locator('#infovis-canvas').boundingBox()
  return { x: box.x + box.width * 0.6 + dx, y: box.y + box.height * 0.5 + dy }
}

// slow, multi-step drag so the app sees real mousemove events (and the video shows it)
async function drag(page, from, to, { alt = false } = {}) {
  await page.mouse.move(from.x, from.y, { steps: 5 })
  if (alt) await page.keyboard.down('Alt')
  await page.mouse.down()
  await page.mouse.move(from.x + (to.x - from.x) * 0.25, from.y + (to.y - from.y) * 0.25, { steps: 8 })
  await page.mouse.move(to.x, to.y, { steps: 20 })
  await page.mouse.up()
  if (alt) await page.keyboard.up('Alt')
}

// names of topics drawn on the canvas: filtered ones fade to alpha 0, hidden ones leave the graph
async function visibleTopics(page) {
  return page.evaluate(() => {
    const names = []
    window.Metamaps.Visualize.mGraph.graph.eachNode(node => {
      const topic = node.getData('topic')
      if (topic && node.getData('alpha') > 0) names.push(topic.get('name'))
    })
    return names.sort()
  })
}

// descriptions of the connections drawn on the canvas
async function visibleSynapses(page) {
  return page.evaluate(() => {
    // each edge is listed from both ends, so collect by synapse id
    const seen = {}
    window.Metamaps.Visualize.mGraph.graph.eachNode(node => {
      node.eachAdjacency(edge => {
        if (edge.getData('alpha') === 0) return
        for (const synapse of edge.getData('synapses') || []) seen[synapse.id] = synapse.get('desc')
      })
    })
    return Object.values(seen).sort()
  })
}

// run a query against the e2e database (for checks the UI can't show)
function sql(query) {
  return execFileSync('bash', ['-c', `source "${path.join(__dirname, 'scripts', 'env.sh')}" && psql -Atq "$E2E_DB" -c "$1"`, '_', query])
    .toString().trim()
}

// click a topic and wait until the app counts it as selected
async function selectTopic(page, name) {
  const p = await topicPoint(page, name)
  await page.mouse.move(p.x, p.y, { steps: 10 })
  await page.mouse.click(p.x, p.y)
  await expect.poll(() => page.evaluate(n => window.Metamaps.Selected.Nodes.some(
    node => node.getData('topic').get('name') === n), name)).toBe(true)
}

// start a fresh map as the signed-in user; returns its id
async function newMap(page) {
  await page.goto('/maps/new')
  await expect(page).toHaveURL(/\/maps\/\d+\?new/)
  await waitForMap(page)
  return Number(page.url().match(/maps\/(\d+)/)[1])
}

// double-click an empty spot (offset from the canvas centre) and type a topic name
async function addTopic(page, name, dx = 0, dy = 0) {
  const spot = await emptyCanvasPoint(page, dx, dy)
  await page.mouse.move(spot.x, spot.y, { steps: 10 })
  await page.mouse.dblclick(spot.x, spot.y)
  await expect(page.locator('#topic_name')).toBeFocused()
  await page.keyboard.type(name, { delay: 40 })
  await page.keyboard.press('Enter')
  await expect.poll(() => topicNames(page)).toContain(name)
  // saved once the topic model has a server id
  await expect.poll(() => page.evaluate(n => {
    const t = window.Metamaps.DataModel.Topics.findWhere({ name: n })
    return Boolean(t && t.id)
  }, name)).toBe(true)
}

// alt-drag from one topic to another, then label the new connection
async function connectTopics(page, from, to, label) {
  await drag(page, await topicPoint(page, from), await topicPoint(page, to), { alt: true })
  await expect(page.locator('#synapse_desc')).toBeFocused()
  await page.keyboard.type(label, { delay: 40 })
  await page.keyboard.press('Enter')
  await expect.poll(() => synapses(page)).toContainEqual({ desc: label, from, to })
}

module.exports = {
  test, expect, step, login, openMap, waitForMap, fitMap, topicNames, synapses, topicPoint, topicMapCoords,
  emptyCanvasPoint, drag, sql, newMap, addTopic, connectTopics, selectTopic, visibleTopics, visibleSynapses,
  USERS, PASSWORD
}
