# A collection as the REST API shows it; `article_count` counts its published articles.
class CollectionSerializer
  def self.call(collection, article_count:)
    {
      id: collection.slug, name: collection.name, description: collection.description, icon: collection.icon,
      position: collection.position, article_count: article_count
    }
  end
end
