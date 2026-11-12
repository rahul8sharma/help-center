# Development data: the OneView project, with its roles, and its collections and articles
# from db/seeds/oneview.yml. Safe to run again.

oneview = Project.find_or_create_by!(slug: "oneview") do |project|
  project.name = "OneView"
  project.description = "Everything you need to run your exhibition in the OneView portal."
  project.brand_color = "#0f766e"
  project.support_email = "support@example.com"
  project.allowed_origins = %w[http://localhost:3100 http://localhost:5000]
end

# The exhibitor portal's user roles (User::ROLES there), keyed as the portal sends them in identify.
ONEVIEW_ROLES = {
  "exhibitor" => "Exhibitor", "csr" => "ESR", "csr_ro" => "ESR View Only", "csr_setup" => "ESR Setup",
  "csr_management" => "ESR Management", "admin" => "Admin", "admin_super" => "Super Admin", "ae" => "Account Executive",
  "transportation" => "Transportation", "accounting" => "Accounting", "accounting_manager" => "Accounting Manager",
  "ar" => "Accounts Receivable"
}.freeze
roles = ONEVIEW_ROLES.map do |key, name|
  oneview.roles.find_or_initialize_by(key: key).tap { |role| role.update!(name: name) }
end

# Upserts by slug, so edits to the YAML reach an existing database; records it doesn't name are left alone.
# Admins and super admins see every seeded article. Each article also goes to a random 1-4 of the other roles;
# the generator is seeded, so running this again picks the same ones.
admin_roles, other_roles = roles.partition { |role| role.key.in?(%w[admin admin_super]) }
random = Random.new(6921)
YAML.load_file(Rails.root.join("db/seeds/oneview.yml"), symbolize_names: true).each_with_index do |data, collection_position|
  collection = oneview.collections.find_or_initialize_by(slug: data[:slug])
  collection.update!(data.slice(:name, :icon, :description).merge(position: collection_position))

  data[:articles].each_with_index do |attributes, position|
    article = oneview.articles.find_or_initialize_by(slug: attributes[:title].parameterize)
    article.update!(attributes.merge(collection: collection, position: position, status: :published, audience: :restricted,
                                        roles: admin_roles + other_roles.sample(random.rand(1..4), random: random)))
  end
end

# The default popup: the new UI release, shown once to everyone.
release = oneview.popups.find_or_initialize_by(title: "Say hello to the new OneView")
release.update!(
  body: "<div>We've given OneView a fresh new look. It's cleaner, faster and easier to find your way around:</div>" \
        "<ul><li><strong>A redesigned dashboard</strong> with your show's key dates and tasks up front</li>" \
        "<li><strong>Simpler navigation</strong>, with everything one or two clicks away</li>" \
        "<li><strong>Help on every page</strong>: press the chat button to ask a question or browse guides</li></ul>" \
        "<div>Everything you saved is right where you left it.</div>",
  footer_text: "Questions about the new look? Ask us in the chat.", link_label: "See what's new",
  link_url: "https://example.com/oneview/whats-new", audience: :everyone, frequency: :once, active: true
)

# The default NPS survey: asked once of everyone, after the release popup (a page shows one or the other).
survey = oneview.nps_surveys.find_or_initialize_by(name: "OneView NPS")
survey.update!(
  NpsSurvey::DEFAULTS.merge(
    question: "How likely are you to recommend OneView to a colleague at another exhibiting company?",
    detractor_follow_up: "Sorry to hear that. What's the one thing we should fix first?",
    passive_follow_up: "Thanks! What would make OneView a 10 for you?",
    promoter_follow_up: "Great to hear! What do you like most about OneView?"
  ).merge(audience: :everyone, frequency: :once, active: true)
)

# The default email: the new UI release, a draft for everyone, personalised with variables. Once sent, it's left as it went.
welcome = oneview.email_campaigns.find_or_initialize_by(name: "New OneView launch")
if welcome.editable?
  welcome.update!(
    subject: %(Meet the new OneView, {{first_name | fallback: "there"}}),
    preheader: "A redesigned dashboard, simpler navigation and help on every page.",
    from_name: "The OneView team", template: :branded, audience: :everyone,
    body: %(<h1>The new OneView is here</h1>) +
          %(<div>Hi {{first_name | fallback: "there"}},</div>) +
          %(<div>We've rebuilt OneView around what exhibitors told us they need most. The next time you sign in, you'll find:</div>) +
          %(<ul><li><strong>A redesigned dashboard</strong> with your show's key dates and open tasks up front</li>) +
          %(<li><strong>Simpler navigation</strong>, with everything one or two clicks away</li>) +
          %(<li><strong>Help on every page</strong>: press the chat button to ask a question or browse the guides</li></ul>) +
          %(<div>Everything you saved is right where you left it, so there's nothing to set up.</div>) +
          %(<div><a href="https://example.com/oneview/whats-new">See everything that's new</a></div>) +
          %(<div>Thanks for exhibiting with us,<br>The OneView team</div>)
  )
end

# The support team for the Inbox. Rahul is the placeholder staff person until login exists; the
# other two are samples, so assigning and handing on chats can be tried with the "You are" switcher.
[ [ "Rahul Sharma", "rahul.sharma@saksoft.com" ], [ "Ananya Iyer", "ananya.iyer@example.com" ], [ "Vikram Rao", "vikram.rao@example.com" ] ].each do |name, email|
  Teammate.find_or_initialize_by(email: email).update!(name: name)
end

# OneView's saved replies, in the order the composer suggests them (the greeting first).
[
  [ "Greeting", %(Hi {{first_name | fallback: "there"}}, I'm {{teammate_name}} from the {{project_name}} team. How can I help?) ],
  [ "Looking into it", "Thanks for the details! Let me look into this for you. It should only take a couple of minutes." ],
  [ "Need more details", "Could you tell me a bit more? Which page were you on, and what did you expect to happen? A screenshot helps too." ],
  [ "Badges and passes", "You can download exhibitor badges from the Badges page once your stand details are complete. Each badge is emailed to the person named on it." ],
  [ "Stand photos", "Stand photos can be uploaded from your exhibitor profile under Photos. We feature them in the show guide if they arrive by the deadline." ],
  [ "Escalating", "I've passed this to our specialist team. They'll get back to you by email within one working day." ],
  [ "Anything else?", "Is there anything else I can help you with today?" ],
  [ "Closing", %(Glad we could sort that out, {{first_name | fallback: "there"}}! I'll close this chat now. If anything else comes up, just start a new one.) ]
].each_with_index do |(title, body), position|
  oneview.saved_replies.find_or_initialize_by(title: title).update!(body: body, position: position)
end

# OneView's AI agent: Microsoft's free Phi-4-mini on this machine's Ollama (`ollama pull phi4-mini`), on by default here.
oneview.ai_agent_settings.update!(enabled: true, guidance: "Call customers exhibitors. For anything about payments or refunds, suggest chatting with the team.")

# The exhibitor portal's local database, as the read-only role help_center_ai (see README: AI agent),
# so the AI agent can answer a signed-in exhibitor about their own booth, orders and bills of lading.
portal = oneview.data_connectors.find_or_initialize_by(name: "OneView portal database")
portal.update!(kind: :postgres, connection_url: "postgres://help_center_ai:help-center-ai-demo@localhost/exhibitor-portal_development")
[
  [ "My booth", "The visitor's booths: company, booth number and size, and each event's name, dates and venue.", <<~SQL ],
    SELECT b.company, b.booth_number, b.booth_size, e.name AS event, e.start_date, e.end_date, e.facility, e.city
    FROM booth_team_members m
    JOIN booth_teams b ON b.id = m.booth_team_id AND b.deleted_at IS NULL
    LEFT JOIN events e ON e.id = b.event_id
    WHERE m.user_id = :user_id
    ORDER BY e.start_date DESC NULLS LAST
  SQL
  [ "My recent orders", "The visitor's 5 latest orders, newest first: number, status, payment and shipping status, total and date.", <<~SQL ],
    SELECT number, state, payment_state, shipment_state, total, completed_at
    FROM spree_orders
    WHERE user_id = :user_id AND completed_at IS NOT NULL
    ORDER BY completed_at DESC LIMIT 5
  SQL
  [ "My bills of lading", "Bills of lading for the visitor's booths, newest first: shipper, carrier, delivery date and time, PRO number, and whether turned in or printed.", <<~SQL ]
    SELECT b.booth_number, l.ship_company, l.ship_city, l.freight_company, l.del_date, l.del_time, l.pro_number, l.turned_in, l.printed_at
    FROM bill_of_ladings l
    JOIN booth_teams b ON b.id = l.booth_team_id
    WHERE l.deleted_at IS NULL
      AND l.booth_team_id IN (SELECT booth_team_id FROM booth_team_members WHERE user_id = :user_id)
    ORDER BY l.created_at DESC LIMIT 10
  SQL
].each_with_index do |(name, description, statement), position|
  portal.queries.find_or_initialize_by(name: name).update!(description: description, statement: statement, position: position)
end

puts <<~TEXT
  Seeded.
    Staff area:  http://localhost:3100
    Widget key:  #{oneview.widget_key}
TEXT
