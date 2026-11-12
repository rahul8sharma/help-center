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

puts <<~TEXT
  Seeded.
    Staff area:  http://localhost:3100
    Widget key:  #{oneview.widget_key}
TEXT
