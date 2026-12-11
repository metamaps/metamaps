/* global describe, it, beforeEach, afterEach */

import { expect } from 'chai'
import sinon from 'sinon'
import jQuery from 'jquery'

import Active from '../../src/Metamaps/Active'
import Cable from '../../src/Metamaps/Cable'
import Control from '../../src/Metamaps/Control'
import DataModel from '../../src/Metamaps/DataModel'
import Map from '../../src/Metamaps/Map'
import Synapse from '../../src/Metamaps/Synapse'
import Topic from '../../src/Metamaps/Topic'
import { ChatView } from '../../src/Metamaps/Views'
import Visualize from '../../src/Metamaps/Visualize'

// Cable.js applies the realtime messages the server broadcasts on "map_<id>".
// The payloads here have the same shape as the ones spec/models/*_callbacks_spec.rb
// pins on the server side, so together they cover the realtime contract end to end.
// Rendering, the network and the canvas are stubbed; the data model is real.
describe('Metamaps.Cable.js', function() {
  let sandbox, ajax, fixtures
  const mapper = new DataModel.Mapper({ id: 1, name: 'me' })
  const other = new DataModel.Mapper({ id: 2, name: 'other' })
  const fakeNode = () => ({ id: 'n', pos: { setc: sinon.spy() } })

  beforeEach(function() {
    sandbox = sinon.sandbox.create()
    global.$ = window.$ = jQuery
    fixtures = {}
    ajax = sandbox.stub(jQuery, 'ajax').callsFake(opts => {
      if (fixtures[opts.url]) opts.success(fixtures[opts.url])
      else if (opts.error) opts.error()
    })
    Active.Mapper = mapper
    Active.Map = new DataModel.Map({ id: 10, user_id: 1, permission: 'commons' })
    DataModel.Mappers = new DataModel.MapperCollection([mapper, other])
    DataModel.Topics = new DataModel.TopicCollection([])
    DataModel.Synapses = new DataModel.SynapseCollection([])
    DataModel.Mappings = new DataModel.MappingCollection([])
    Visualize.mGraph = { plot: sandbox.spy() }
  })

  afterEach(function() {
    sandbox.restore()
  })

  describe('topicAdded', function() {
    const event = (permission = 'public') => ({
      type: 'topicAdded',
      topic: { id: 5, permission, user_id: 2, collaborator_ids: [] },
      mapping_id: 50
    })

    beforeEach(function() {
      fixtures['/topics/5.json'] = { id: 5, name: 'New topic', user_id: 2, permission: 'public', collaborator_ids: [] }
      fixtures['/mappings/50.json'] = { id: 50, map_id: 10, mappable_type: 'Topic', mappable_id: 5, xloc: 1, yloc: 2 }
    })

    it('fetches the full topic and mapping, then renders it', function() {
      const render = sandbox.stub(Topic, 'renderTopic')
      Cable.topicAdded(event())
      expect(ajax.args.map(a => a[0].url)).to.have.members(['/topics/5.json', '/mappings/50.json'])
      expect(DataModel.Topics.get(5).get('name')).to.equal('New topic')
      expect(render.calledOnce).to.equal(true)
      expect(render.firstCall.args[0].id).to.equal(50) // mapping
      expect(render.firstCall.args[1].id).to.equal(5) // topic
    })

    it("ignores a private topic the viewer can't see, without asking the server", function() {
      const render = sandbox.stub(Topic, 'renderTopic')
      Cable.topicAdded(event('private'))
      expect(ajax.called).to.equal(false)
      expect(render.called).to.equal(false)
    })

    it('ignores a topic that is already on the map', function() {
      const render = sandbox.stub(Topic, 'renderTopic')
      DataModel.Topics.add({ id: 5, name: 'Already here', user_id: 2, collaborator_ids: [] })
      Cable.topicAdded(event())
      expect(render.called).to.equal(false)
    })
  })

  describe('synapseAdded', function() {
    it('fetches the full synapse and mapping, then renders the connection', function() {
      const render = sandbox.stub(Synapse, 'renderSynapse')
      const node1 = fakeNode()
      const node2 = fakeNode()
      DataModel.Topics.add([
        { id: 5, user_id: 2, permission: 'public', collaborator_ids: [], node: node1 },
        { id: 6, user_id: 2, permission: 'public', collaborator_ids: [], node: node2 }
      ])
      fixtures['/synapses/7.json'] = { id: 7, topic1_id: 5, topic2_id: 6, desc: 'leads to', user_id: 2,
                                       permission: 'public', collaborator_ids: [] }
      fixtures['/mappings/70.json'] = { id: 70, map_id: 10, mappable_type: 'Synapse', mappable_id: 7 }
      const visible = { permission: 'public', user_id: 2, collaborator_ids: [] }
      Cable.synapseAdded({
        type: 'synapseAdded',
        synapse: Object.assign({ id: 7 }, visible),
        topic1: Object.assign({ id: 5 }, visible),
        topic2: Object.assign({ id: 6 }, visible),
        mapping_id: 70
      })
      expect(render.calledOnce).to.equal(true)
      const [mapping, synapse, n1, n2] = render.firstCall.args
      expect([mapping.id, synapse.id, n1, n2]).to.deep.equal([70, 7, node1, node2])
    })
  })

  describe('topicMoved', function() {
    it('updates the mapping and the node, then redraws', function() {
      const node = fakeNode()
      DataModel.Topics.add({ id: 5, user_id: 2, collaborator_ids: [], node })
      DataModel.Mappings.add({ id: 50, map_id: 10, mappable_type: 'Topic', mappable_id: 5, xloc: 0, yloc: 0 })
      Cable.topicMoved({ type: 'topicMoved', id: 5, mapping_id: 50, x: 100, y: -40 })
      expect(DataModel.Mappings.get(50).get('xloc')).to.equal(100)
      expect(DataModel.Mappings.get(50).get('yloc')).to.equal(-40)
      expect(node.pos.setc.calledWith(100, -40)).to.equal(true)
      expect(Visualize.mGraph.plot.called).to.equal(true)
    })
  })

  describe('topicUpdated', function() {
    it('refetches the topic and keeps its node', function() {
      const node = fakeNode()
      const topic = DataModel.Topics.add({ id: 5, name: 'Old', user_id: 2, collaborator_ids: [], node })
      sandbox.stub(topic, 'fetch').callsFake(opts => {
        topic.set({ name: 'New', node: undefined })
        opts.success(topic)
      })
      const changed = sinon.spy()
      topic.on('changeByOther', changed)
      Cable.topicUpdated({ type: 'topicUpdated', id: 5 })
      expect(topic.get('name')).to.equal('New')
      expect(topic.get('node')).to.equal(node)
      expect(changed.calledOnce).to.equal(true)
    })

    it('ignores topics that are not on this map', function() {
      expect(() => Cable.topicUpdated({ type: 'topicUpdated', id: 999 })).not.to.throw()
    })
  })

  describe('topicRemoved', function() {
    it('hides the node and drops the topic and its mapping', function() {
      const hide = sandbox.stub(Control, 'hideNode')
      DataModel.Topics.add({ id: 5, user_id: 2, collaborator_ids: [], node: { id: 'node5' } })
      DataModel.Mappings.add({ id: 50, map_id: 10, mappable_type: 'Topic', mappable_id: 5 })
      Cable.topicRemoved({ type: 'topicRemoved', id: 5, mapping_id: 50 })
      expect(hide.calledWith('node5')).to.equal(true)
      expect(DataModel.Topics.get(5)).to.equal(undefined)
      expect(DataModel.Mappings.get(50)).to.equal(undefined)
    })
  })

  describe('messageCreated', function() {
    it("adds someone else's chat message", function() {
      const add = sandbox.stub(ChatView, 'addMessages')
      Cable.messageCreated({ type: 'messageCreated', message: { id: 1, user_id: 2, message: 'hi' } })
      expect(add.calledOnce).to.equal(true)
      expect(add.firstCall.args[0].first().get('message')).to.equal('hi')
    })

    it('skips your own message (it was already added when you sent it)', function() {
      const add = sandbox.stub(ChatView, 'addMessages')
      Cable.messageCreated({ type: 'messageCreated', message: { id: 1, user_id: 1, message: 'hi' } })
      expect(add.called).to.equal(false)
    })
  })

  describe('mapUpdated', function() {
    function updateTo(attrs) {
      sandbox.stub(Active.Map, 'fetch').callsFake(opts => {
        Active.Map.set(attrs)
        opts.success(Active.Map)
      })
      Cable.mapUpdated({ type: 'mapUpdated' })
    }

    it('tells a viewer who lost edit rights', function() {
      Active.Mapper = other // can edit while the map is commons
      const cantEdit = sandbox.stub(Map, 'cantEditNow')
      updateTo({ permission: 'public' })
      expect(cantEdit.calledOnce).to.equal(true)
    })

    it('tells a viewer who gained edit rights', function() {
      Active.Mapper = other
      Active.Map.set('permission', 'public')
      const canEdit = sandbox.stub(Map, 'canEditNow')
      updateTo({ permission: 'commons' })
      expect(canEdit.calledOnce).to.equal(true)
    })

    it('otherwise just refreshes the map info', function() {
      const changed = sinon.spy()
      Active.Map.on('changeByOther', changed)
      updateTo({ name: 'Renamed' })
      expect(changed.calledOnce).to.equal(true)
    })
  })
})
