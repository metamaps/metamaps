# Seed data for the browser tests, also handy for local development.
# e2e/scripts/prepare-db.sh runs it after db:seed; by hand: bundle exec rails runner e2e/seed.rb
# Goes through the normal models, so callbacks, events and follows fire as they would on the site.

abort 'refusing to run outside development' unless Rails.env.development?
abort 'sample data already loaded (found "Climate Action Plan")' if Map.exists?(name: 'Climate Action Plan')

PASSWORD = 'toolsplusconsciousness'

def person(name, email, code)
  User.find_by(email: email) || User.new(name: name, email: email, password: PASSWORD,
                                         code: code, joinedwithcode: 'qwertyui').tap { |u| u.save!(validate: false) }
end

user  = User.find_by!(email: 'user@user.com')
admin = User.find_by!(email: 'admin@admin.com')
alice = person('alice', 'alice@example.com', 'alicecod')
bob   = person('bob', 'bob@example.com', 'bobcode1')

def mc(name)
  Metacode.find_by!(name: name)
end

def new_map(owner, name, permission, desc, featured: false)
  Map.create!(name: name, desc: desc, permission: permission, user: owner,
              updated_by: owner, arranged: true, featured: featured)
end

# topics: [[name, metacode, x, y, extra attrs]], synapses: [[from, to, desc]]
def fill(map, author, topics, synapses)
  by_name = {}
  topics.each do |name, metacode, x, y, extra|
    topic = Topic.create!({ name: name, metacode: mc(metacode), user: author, updated_by: author,
                            permission: map.permission, desc: '', link: '' }.merge(extra || {}))
    Mapping.create!(map: map, mappable: topic, user: author, updated_by: author, xloc: x, yloc: y)
    by_name[name] = topic
  end
  synapses.each do |from, to, desc|
    synapse = Synapse.create!(topic1: by_name.fetch(from), topic2: by_name.fetch(to), desc: desc,
                              category: 'from-to', user: author, updated_by: author, permission: map.permission)
    Mapping.create!(map: map, mappable: synapse, user: author, updated_by: author)
  end
  by_name
end

# 1. commons map anyone logged in can edit, featured, with chat
climate = new_map(user, 'Climate Action Plan', 'commons',
                  'A shared map of local climate actions. Anyone signed in can add to it.', featured: true)
climate_topics = fill(climate, user, [
  ['Reduce city emissions 50% by 2035', 'Aim', 0, 0, { desc: 'The **headline goal** agreed at the 2026 council meeting.' }],
  ['Transport', 'Subject', -300, -150],
  ['Buildings', 'Subject', 300, -150],
  ['Energy', 'Subject', 0, 250],
  ['Protected bike lanes on Main St', 'Action', -500, -300, { link: 'https://en.wikipedia.org/wiki/Segregated_cycle_facility' }],
  ['Free transit pilot', 'Idea', -150, -350],
  ['Who pays for the transit pilot?', 'Question', -150, -500],
  ['Heat pump rebates', 'Action', 450, -320],
  ['Building retrofit standard', 'Decision', 300, -420],
  ['Community solar co-op', 'Project', 0, 450],
  ['Grid capacity is limited downtown', 'Problem', 220, 380],
  ['Copenhagen 2025 plan', 'Reference', -320, 330, { link: 'https://en.wikipedia.org/wiki/Copenhagen' }]
], [
  ['Transport', 'Reduce city emissions 50% by 2035', 'contributes to'],
  ['Buildings', 'Reduce city emissions 50% by 2035', 'contributes to'],
  ['Energy', 'Reduce city emissions 50% by 2035', 'contributes to'],
  ['Protected bike lanes on Main St', 'Transport', 'part of'],
  ['Free transit pilot', 'Transport', 'part of'],
  ['Who pays for the transit pilot?', 'Free transit pilot', 'questions'],
  ['Heat pump rebates', 'Buildings', 'part of'],
  ['Building retrofit standard', 'Buildings', 'part of'],
  ['Community solar co-op', 'Energy', 'part of'],
  ['Grid capacity is limited downtown', 'Community solar co-op', 'blocks'],
  ['Copenhagen 2025 plan', 'Transport', 'inspired by']
])
alice_topic = Topic.create!(name: 'Car-free Sundays', metacode: mc('Idea'), user: alice, updated_by: alice,
                            permission: 'commons', desc: 'Added by alice, to test other people\'s topics.', link: '')
Mapping.create!(map: climate, mappable: alice_topic, user: alice, updated_by: alice, xloc: -600, yloc: -80)
s = Synapse.create!(topic1: alice_topic, topic2: climate_topics['Transport'], desc: 'part of', category: 'from-to',
                    user: alice, updated_by: alice, permission: 'commons')
Mapping.create!(map: climate, mappable: s, user: alice, updated_by: alice)
[[user, 'Welcome! Add anything you think is missing.'],
 [alice, 'I added Car-free Sundays under Transport.'],
 [user, 'Nice. Can someone look into the grid capacity problem?']].each do |author, text|
  Message.create!(user: author, resource: climate, message: text)
end

# 2. public map owned by admin; user is a collaborator; shares a topic with map 1
roadmap = new_map(admin, 'Product Roadmap 2027', 'public',
                  'Public, so everyone can see it, but only admin and collaborators (user) can edit.')
fill(roadmap, admin, [
  ['Metamaps 2027', 'Aim', 0, 0],
  ['Upgrade to Rails 8', 'Task', -250, -150],
  ['Move to new server', 'Task', 250, -150],
  ['Browser test suite', 'Project', -250, 150],
  ['Mobile editing', 'Opportunity', 250, 150],
  ['Is anyone using the API?', 'Open Issue', 0, 300]
], [
  ['Upgrade to Rails 8', 'Metamaps 2027', 'part of'],
  ['Move to new server', 'Metamaps 2027', 'part of'],
  ['Browser test suite', 'Upgrade to Rails 8', 'enables'],
  ['Mobile editing', 'Metamaps 2027', 'maybe part of']
])
UserMap.create!(map: roadmap, user: user)
shared = climate_topics['Community solar co-op']
Mapping.create!(map: roadmap, mappable: shared, user: admin, updated_by: admin, xloc: 450, yloc: 300)

# 3. private map owned by user, with a "Metamap" topic linking to map 2
notes = new_map(user, 'Personal Research Notes', 'private', 'Private: only user can see this.')
fill(notes, user, [
  ['Reading list', 'List', 0, 0],
  ['Thinking in Systems', 'Reference', -200, 120, { link: 'https://en.wikipedia.org/wiki/Thinking_In_Systems:_A_Primer' }],
  ['Leverage points', 'Model', 200, 120],
  ['Why do plans stall?', 'Question', 0, 250],
  ['See the roadmap', 'Metamap', 0, -180, { link: "http://#{ENV.fetch('MAILER_DEFAULT_URL', 'localhost:3000')}/maps/#{roadmap.id}" }]
], [
  ['Thinking in Systems', 'Reading list', 'on'],
  ['Leverage points', 'Thinking in Systems', 'from'],
  ['Why do plans stall?', 'Leverage points', 'relates to']
])

# 4. private map owned by alice, with a pending access request from user (test 9 has bob request it)
retro = new_map(alice, 'Team Retrospective', 'private', 'Private to alice. user has asked for access.')
fill(retro, alice, [
  ['What went well', 'Pro', -200, 0],
  ['What to improve', 'Con', 200, 0],
  ['Shipped CI', 'Experience', -200, 150]
], [['Shipped CI', 'What went well', 'example of']])
AccessRequest.create!(user: user, map: retro)

# 5. an empty public map, and some stars
new_map(bob, 'Empty Map', 'public', 'Nothing here yet.')
Star.create!(user: user, map: roadmap)
Star.create!(user: alice, map: climate)
Star.create!(user: bob, map: climate)

puts "users: #{User.count}, maps: #{Map.count}, topics: #{Topic.count}, synapses: #{Synapse.count}, " \
     "mappings: #{Mapping.count}, messages: #{Message.count}, access requests: #{AccessRequest.count}"
Map.order(:id).each { |m| puts "  /maps/#{m.id}  #{m.permission.ljust(8)} #{m.user.name.ljust(6)} #{m.name}" }
