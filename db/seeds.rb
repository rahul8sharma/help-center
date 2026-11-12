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

puts <<~TEXT
  Seeded.
    Staff area:  http://localhost:3100
    Widget key:  #{oneview.widget_key}
TEXT
