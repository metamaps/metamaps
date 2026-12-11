/* global describe, it, before, after */

import { expect } from 'chai'
import jQuery from 'jquery'

import Import from '../../src/Metamaps/Import.js'

const TSV = [
  'Topics',
  'Id\tName\tMetacode\tX\tY\tURL',
  '1\tOcean cleanup\tProject\t-250\t0\thttps://a.org',
  '2\tFewer plastics\tAim\t250\t0\t',
  '',
  'Synapses',
  'Topic1\tTopic2\tLabel\tDirection',
  '1\t2\treduces\tfrom-to'
].join('\n')

const CSV = [
  'Topics',
  'Id,Name,Metacode,X,Y',
  '1,Ocean cleanup,Project,-250,0',
  '2,Fewer plastics,Aim,250,0',
  '',
  'Synapses',
  'Topic1,Topic2,Desc,Category',
  '1,2,reduces,from-to'
].join('\n')

describe('Metamaps.Import.js', function() {
  it('has a topic whitelist', function() {
    expect(Import.topicWhitelist).to.deep.equal(
      ['id', 'name', 'metacode', 'x', 'y', 'description', 'link', 'permission']
    )
  })

  describe('normalizeKey', function() {
    it('lowercases and strips spaces', function() {
      expect(Import.normalizeKey('Topic 1')).to.equal('topic1')
    })

    it('maps the common aliases', function() {
      expect(Import.normalizeKey('URL')).to.equal('link')
      expect(Import.normalizeKey('Title')).to.equal('name')
      expect(Import.normalizeKey('Label')).to.equal('desc')
      expect(Import.normalizeKey('Description')).to.equal('desc')
      expect(Import.normalizeKey('Direction')).to.equal('category')
    })
  })

  describe('parseTabbedString (pasted spreadsheet / TSV)', function() {
    const results = Import.parseTabbedString(TSV)

    it('reads topics, normalizing headers and parsing numbers', function() {
      expect(results.topics).to.deep.equal([
        { id: 1, name: 'Ocean cleanup', metacode: 'Project', x: -250, y: 0, link: 'https://a.org' },
        { id: 2, name: 'Fewer plastics', metacode: 'Aim', x: 250, y: 0, link: '' }
      ])
    })

    it('reads synapses', function() {
      expect(results.synapses).to.deep.equal([
        { topic1: 1, topic2: 2, desc: 'reduces', category: 'from-to' }
      ])
    })

    it('handles Windows line endings', function() {
      expect(Import.parseTabbedString(TSV.replace(/\n/g, '\r\n'))).to.deep.equal(results)
    })
  })

  describe('handleCSV', function() {
    // handleCSV uses $.Deferred; the browser gets jQuery from the page
    let originalHandle
    before(function() {
      global.$ = window.$ = jQuery
      originalHandle = Import.handle
    })
    after(function() {
      Import.handle = originalHandle
    })

    it('parses the Topics and Synapses sections and hands them on', function(done) {
      Import.handle = results => {
        expect(results.topics.map(t => t.Name)).to.deep.equal(['Ocean cleanup', 'Fewer plastics'])
        expect(results.topics[0]).to.include({ Id: '1', Metacode: 'Project', X: '-250' })
        expect(results.synapses).to.deep.equal([{ Topic1: '1', Topic2: '2', Desc: 'reduces', Category: 'from-to' }])
        done()
      }
      Import.handleCSV(CSV)
    })
  })
})
