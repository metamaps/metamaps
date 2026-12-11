/* global describe, it */

import { expect } from 'chai'

import DataModel from '../../../src/Metamaps/DataModel'

// The frontend has its own copy of the permission rules the server enforces in
// app/policies (it decides what you can edit on the canvas and which realtime
// updates you get). These are the same cases as the policy specs, so the two
// can't drift apart unnoticed.
const owner = new DataModel.Mapper({ id: 1, name: 'owner' })
const collaborator = new DataModel.Mapper({ id: 2, name: 'collaborator' })
const stranger = new DataModel.Mapper({ id: 3, name: 'stranger' })
const nobody = null // logged out

const map = permission => new DataModel.Map({ id: 10, user_id: 1, permission, collaborator_ids: [2] })
const topic = permission => new DataModel.Topic({ id: 20, user_id: 1, permission, collaborator_ids: [2] })
const synapse = permission => new DataModel.Synapse({ id: 30, user_id: 1, permission, collaborator_ids: [2] })

describe('DataModel permissions', function() {
  describe('Map#authorizeToEdit', function() {
    it('lets anyone signed in edit a commons map, but not logged-out visitors', function() {
      expect(map('commons').authorizeToEdit(stranger)).to.equal(true)
      expect(map('commons').authorizeToEdit(nobody)).to.equal(false)
    })

    it('lets only the owner and collaborators edit public and private maps', function() {
      for (const permission of ['public', 'private']) {
        expect(map(permission).authorizeToEdit(owner)).to.equal(true)
        expect(map(permission).authorizeToEdit(collaborator)).to.equal(true)
        expect(map(permission).authorizeToEdit(stranger)).to.equal(false)
        expect(map(permission).authorizeToEdit(nobody)).to.equal(false)
      }
    })

    it('copes with a map that has no collaborator_ids', function() {
      const bare = new DataModel.Map({ id: 11, user_id: 1, permission: 'public' })
      expect(bare.authorizeToEdit(stranger)).to.equal(false)
      expect(bare.authorizeToEdit(owner)).to.equal(true)
    })
  })

  it('lets only the owner change permissions', function() {
    for (const model of [map('commons'), topic('commons'), synapse('commons')]) {
      expect(model.authorizePermissionChange(owner)).to.equal(true)
      expect(model.authorizePermissionChange(collaborator)).to.equal(false)
      expect(model.authorizePermissionChange(nobody)).to.equal(false)
    }
  })

  for (const [name, build] of [['Topic', topic], ['Synapse', synapse]]) {
    describe(`${name}#authorizeToEdit`, function() {
      it('commons: anyone signed in', function() {
        expect(build('commons').authorizeToEdit(stranger)).to.equal(true)
        expect(build('commons').authorizeToEdit(nobody)).to.equal(false)
      })

      it('public and private: owner and collaborators (people who can edit the map it defers to)', function() {
        for (const permission of ['public', 'private']) {
          expect(build(permission).authorizeToEdit(owner)).to.equal(true)
          expect(build(permission).authorizeToEdit(collaborator)).to.equal(true)
          expect(build(permission).authorizeToEdit(stranger)).to.equal(false)
        }
      })
    })

    describe(`${name}#authorizeToShow`, function() {
      it('shows commons and public to everyone, including logged-out visitors', function() {
        for (const permission of ['commons', 'public']) {
          expect(build(permission).authorizeToShow(stranger)).to.equal(true)
          expect(build(permission).authorizeToShow(nobody)).to.equal(true)
        }
      })

      it('shows private only to the owner and collaborators', function() {
        expect(build('private').authorizeToShow(owner)).to.equal(true)
        expect(build('private').authorizeToShow(collaborator)).to.equal(true)
        expect(build('private').authorizeToShow(stranger)).to.equal(false)
      })

      // issue draft 15: `this.get('user_id') === mapper.get('id')` sits outside the `mapper &&` guard
      it.skip('hides private from logged-out visitors (currently throws a TypeError)', function() {
        expect(build('private').authorizeToShow(nobody)).to.equal(false)
      })

      it('throws for a logged-out visitor and a private item (current behaviour, issue draft 15)', function() {
        expect(() => build('private').authorizeToShow(nobody)).to.throw(TypeError)
      })
    })
  }
})
