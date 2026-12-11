/* global describe, it */

import { expect } from 'chai'

import reducer from '../../../realtime/reducer'

// The Node realtime server keeps who is on which map (and in a video call) in this
// redux state. Actions are dispatched as realtime/global.js does: JOIN_MAP and
// JOIN_CALL carry the client's data; LEAVE_MAP, LEAVE_CALL and DISCONNECT carry
// the socket, which remembers userid and mapid from JOIN_MAP.
const join = (userid, mapid) => ({ type: 'JOIN_MAP', payload: { userid, mapid, username: `user${userid}`, avatar: 'a.png' } })
const leave = (userid, mapid) => ({ type: 'LEAVE_MAP', payload: { userid, mapid } })
const joinCall = (id, mapid) => ({ type: 'JOIN_CALL', payload: { id, mapid } })
const leaveCall = (userid, mapid) => ({ type: 'LEAVE_CALL', payload: { userid, mapid } })
const disconnect = (userid, mapid) => ({ type: 'DISCONNECT', payload: { userid, mapid } })
const run = (...actions) => actions.reduce(reducer, undefined)

describe('realtime/reducer.js', function() {
  it('starts empty', function() {
    expect(reducer(undefined, { type: '@@INIT' })).to.deep.equal({ connectedPeople: {}, liveMaps: {} })
  })

  it('adds a person to a map when they join', function() {
    const state = run(join(1, 10))
    expect(state.connectedPeople).to.deep.equal({ 1: { id: 1, username: 'user1', avatar: 'a.png' } })
    expect(state.liveMaps).to.deep.equal({ 10: { 1: 0 } })
  })

  it('keeps the map while someone is still on it', function() {
    const state = run(join(1, 10), join(2, 10), leave(1, 10))
    expect(state.liveMaps).to.deep.equal({ 10: { 2: 0 } })
    expect(Object.keys(state.connectedPeople)).to.deep.equal(['2'])
  })

  it('removes the map when the last person leaves', function() {
    expect(run(join(1, 10), leave(1, 10))).to.deep.equal({ connectedPeople: {}, liveMaps: {} })
  })

  it('keeps someone connected while they are still on another map', function() {
    const state = run(join(1, 10), join(1, 20), leave(1, 10))
    expect(state.liveMaps).to.deep.equal({ 20: { 1: 0 } })
    expect(Object.keys(state.connectedPeople)).to.deep.equal(['1'])
  })

  it('ignores leaving from a socket that never joined a map', function() {
    const state = run(join(1, 10), leave(undefined, undefined))
    expect(state.liveMaps).to.deep.equal({ 10: { 1: 0 } })
  })

  it('marks people who join a video call', function() {
    const state = run(join(1, 10), join(2, 10), joinCall(1, 10))
    expect(state.liveMaps[10]).to.deep.equal({ 1: 1, 2: 0 })
  })

  it('ends the call for everyone when one of the last two leaves it', function() {
    const state = run(join(1, 10), join(2, 10), joinCall(1, 10), joinCall(2, 10), leaveCall(1, 10))
    expect(state.liveMaps[10]).to.deep.equal({ 1: 0, 2: 0 })
  })

  it('keeps the call going for others when there are more people', function() {
    const state = run(join(1, 10), join(2, 10), join(3, 10),
      joinCall(1, 10), joinCall(2, 10), joinCall(3, 10), leaveCall(1, 10))
    expect(state.liveMaps[10]).to.deep.equal({ 1: 0, 2: 1, 3: 1 })
  })

  it('removes someone who disconnects, ending a two-person call', function() {
    const state = run(join(1, 10), join(2, 10), joinCall(1, 10), joinCall(2, 10), disconnect(1, 10))
    expect(state.liveMaps).to.deep.equal({ 10: { 2: 0 } })
    expect(Object.keys(state.connectedPeople)).to.deep.equal(['2'])
  })
})
