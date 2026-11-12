FactoryBot.define do
  factory :role do
    project
    sequence(:name) { |n| "Role #{n}" }
  end

  factory :article_role do
    article
    role { association(:role, project: article.project) }
  end
end
