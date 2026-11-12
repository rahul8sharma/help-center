# Development data: the OneView project, with its collections and articles from db/seeds/oneview.yml.
# Safe to run again.

oneview = Project.find_or_create_by!(slug: "oneview") do |project|
  project.name = "OneView"
  project.description = "Everything you need to run your exhibition in the OneView portal."
  project.brand_color = "#0f766e"
  project.support_email = "support@example.com"
  project.allowed_origins = %w[http://localhost:3100 http://localhost:5000]
end

# Upserts by slug, so edits to the YAML reach an existing database; records it doesn't name are left alone.
YAML.load_file(Rails.root.join("db/seeds/oneview.yml"), symbolize_names: true).each_with_index do |data, collection_position|
  collection = oneview.collections.find_or_initialize_by(slug: data[:slug])
  collection.update!(data.slice(:name, :icon, :description).merge(position: collection_position))

  data[:articles].each_with_index do |attributes, position|
    article = oneview.articles.find_or_initialize_by(slug: attributes[:title].parameterize)
    article.update!(attributes.merge(collection: collection, position: position))
    Articles::Publish.call(article: article) unless article.published?
  end
end

puts <<~TEXT
  Seeded.
    Staff area:  http://localhost:3100
    Widget key:  #{oneview.widget_key}
TEXT
