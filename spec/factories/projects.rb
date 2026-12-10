FactoryBot.define do
  factory :project do
    sequence(:name) { |n| "Product #{n}" }
    brand_color { "#0f766e" }
    support_email { "support@example.com" }
    allowed_origins { [ "https://portal.example.com" ] }

    trait :with_logo do
      logo { Rack::Test::UploadedFile.new(StringIO.new(%(<svg xmlns="http://www.w3.org/2000/svg"/>)), "image/svg+xml", original_filename: "logo.svg") }
    end
  end
end
