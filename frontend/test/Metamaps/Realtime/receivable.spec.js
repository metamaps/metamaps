/* global describe, it, beforeEach, afterEach */

import { expect } from 'chai'
import sinon from 'sinon'
import Backbone from 'backbone'
import jQuery from 'jquery'

import Active from '../../../src/Metamaps/Active'
import DataModel from '../../../src/Metamaps/DataModel'
import GlobalUI from '../../../src/Metamaps/GlobalUI'
import { ChatView } from '../../../src/Metamaps/Views'
import Visualize from '../../../src/Metamaps/Visualize'
import {
  newMapper, mapperListUpdated, lostMapper, topicDragged, peerCoordsUpdated
} from '../../../src/Metamaps/Realtime/receivable'

// Handlers for messages from the Node realtime server: who's on the map,
// live cursors and live dragging. Each takes the Realtime object as `self`.
describe('Metamaps.Realtime receivable', function() {
  let sandbox, self

  beforeEach(function() {
    sandbox = sinon.sandbox.create()
    global.$ = window.$ = jQuery // the handlers use the page's jQuery
    Active.Mapper = new DataModel.Mapper({ id: 1, name: 'me' })
    Active.Map = new DataModel.Map({ id: 10, user_id: 1, permission: 'commons' })
    ChatView.participants = new Backbone.Collection()
    ChatView.sound = { play: sandbox.spy(), stop: sandbox.spy() }
    sandbox.stub(ChatView, 'render')
    sandbox.stub(GlobalUI, 'notifyUser')
    self = {
      mappersOnMap: {},
      createCompass: sandbox.spy(),
      sendMapperInfo: sandbox.spy(),
      inviteACall: sandbox.spy(),
      positionPeerIcon: sandbox.spy(),
      positionPeerIcons: sandbox.spy(),
      countOthersInConversation: () => 0,
      callEnded: sandbox.spy()
    }
  })

  afterEach(function() {
    sandbox.restore()
  })

  describe('newMapper (someone joins the map)', function() {
    const alice = { userid: 2, username: 'alice', avatar: 'a.png' }

    it('adds them to the who-is-here list, announces them and tells them who we are', function() {
      newMapper(self)(alice)
      expect(self.mappersOnMap[2]).to.include({ id: 2, name: 'alice', image: 'a.png' })
      expect(ChatView.participants.pluck('name')).to.deep.equal(['alice'])
      expect(ChatView.sound.play.calledWith('joinmap')).to.equal(true)
      expect(GlobalUI.notifyUser.firstCall.args[0]).to.include('alice just joined the map')
      expect(self.createCompass.calledOnce).to.equal(true)
      expect(self.sendMapperInfo.calledWith(2)).to.equal(true)
    })

    it('ignores our own join message', function() {
      newMapper(self)({ userid: 1, username: 'me', avatar: 'me.png' })
      expect(ChatView.participants.length).to.equal(0)
      expect(self.sendMapperInfo.called).to.equal(false)
    })
  })

  describe('mapperListUpdated (someone already here tells us about themselves)', function() {
    it('adds them to the who-is-here list', function() {
      mapperListUpdated(self)({ userid: 3, username: 'bob', avatar: 'b.png', userinconversation: false })
      expect(self.mappersOnMap[3]).to.include({ name: 'bob' })
      expect(ChatView.participants.pluck('name')).to.deep.equal(['bob'])
    })

    // issue draft 11: on a fresh page load the socket can join the map before
    // Realtime.setupChat() has created ChatView.participants, so this reply is lost
    it('throws if the chat panel is not set up yet (current behaviour, issue draft 11)', function() {
      ChatView.participants = undefined
      expect(() => mapperListUpdated(self)({ userid: 3, username: 'bob', avatar: 'b.png' })).to.throw(TypeError)
    })

    it.skip('is not lost when it arrives before the chat panel is set up (issue draft 11)', function() {
      ChatView.participants = undefined
      mapperListUpdated(self)({ userid: 3, username: 'bob', avatar: 'b.png' })
      ChatView.setNewMap()
      expect(ChatView.participants.pluck('name')).to.include('bob')
    })
  })

  describe('lostMapper (someone leaves)', function() {
    it('removes them from the list', function() {
      newMapper(self)({ userid: 2, username: 'alice', avatar: 'a.png' })
      lostMapper(self)({ userid: 2, username: 'alice' })
      expect(self.mappersOnMap[2]).to.equal(undefined)
      expect(ChatView.participants.length).to.equal(0)
    })
  })

  describe('topicDragged (live drag preview)', function() {
    it('moves the dragged topics on our canvas and redraws', function() {
      const setc = sandbox.spy()
      DataModel.Topics = new DataModel.TopicCollection([{ id: 5, user_id: 2, collaborator_ids: [], node: { pos: { setc } } }])
      Visualize.mGraph = { plot: sandbox.spy() }
      topicDragged(self)({ 5: { x: 30, y: 40 } })
      expect(setc.calledWith(30, 40)).to.equal(true)
      expect(Visualize.mGraph.plot.called).to.equal(true)
    })
  })

  describe('peerCoordsUpdated (live cursors)', function() {
    it("records a known mapper's cursor", function() {
      self.mappersOnMap[2] = { coords: { x: 0, y: 0 } }
      peerCoordsUpdated(self)({ userid: 2, usercoords: { x: 7, y: 8 } })
      expect(self.mappersOnMap[2].coords).to.deep.equal({ x: 7, y: 8 })
    })

    it("ignores cursors of people we don't know are here", function() {
      expect(() => peerCoordsUpdated(self)({ userid: 9, usercoords: { x: 7, y: 8 } })).not.to.throw()
    })
  })
})
