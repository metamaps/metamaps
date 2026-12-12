/* global describe, it, beforeEach, afterEach */

import { expect } from 'chai'
import sinon from 'sinon'
import jQuery from 'jquery'

import Active from '../../src/Metamaps/Active'
import DataModel from '../../src/Metamaps/DataModel'
import Mapper from '../../src/Metamaps/Mapper'
import SynapseCard from '../../src/Metamaps/SynapseCard'

// /users/:id.json needs a login, so the creator's avatar comes from data the page already has
describe('Metamaps.SynapseCard.js add_user_info', function() {
  let sandbox, get
  const synapse = new DataModel.Synapse({ id: 7, user_id: 2, user_name: 'other', user_image: '/full.png' })
  const avatar = () => jQuery('#edgeUser img').attr('src')

  beforeEach(function() {
    sandbox = sinon.sandbox.create()
    global.$ = window.$ = jQuery
    jQuery('body').html('<div id="editSynLowerBar"></div>')
    get = sandbox.stub(Mapper, 'get').callsFake((id, cb) => cb(new DataModel.Mapper({ id, image: '/fetched.png' })))
    DataModel.Mappers = new DataModel.MapperCollection([])
  })

  afterEach(function() {
    sandbox.restore()
    Active.Mapper = null
  })

  it("uses the map's mapper list when the creator is in it", function() {
    DataModel.Mappers.add({ id: 2, image: '/known.png' })
    SynapseCard.add_user_info(synapse)
    expect(avatar()).to.equal('/known.png')
    expect(get.called).to.equal(false)
  })

  it('fetches the creator when signed in', function() {
    Active.Mapper = new DataModel.Mapper({ id: 1 })
    SynapseCard.add_user_info(synapse)
    expect(avatar()).to.equal('/fetched.png')
  })

  it("uses the synapse's own user_image when logged out", function() {
    Active.Mapper = null
    SynapseCard.add_user_info(synapse)
    expect(avatar()).to.equal('/full.png')
    expect(get.called).to.equal(false)
  })
})
