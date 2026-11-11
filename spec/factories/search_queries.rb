FactoryBot.define do
  factory :search_query do
    project
    source { :site }
    query { "bill of lading" }
    results_count { 1 }
  end
end
