# SimpleCov has to start before the application code is loaded.
require "simplecov"
SimpleCov.start "rails" do
  coverage_dir ENV.fetch("COVERAGE_DIR", "coverage")
  enable_coverage :branch
  skip %w[/spec/ /db/ /config/]
  group "Queries", "app/queries"
  group "Services", "app/services"
  group "Abilities", "app/abilities"

  # The project rule is 100% line and branch coverage for every file. Enforce
  # it on full runs only, so running a single spec file doesn't fail.
  if RSpec.configuration.files_to_run.size >= Dir[File.expand_path("**/*_spec.rb", __dir__)].size
    coverage(:line) { minimum 100, per: :file }
    coverage(:branch) { minimum 100, per: :file }
  end
end

require "spec_helper"
ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
abort("The Rails environment is running in production mode!") if Rails.env.production?
require "rspec/rails"

Rails.root.glob("spec/support/**/*.rb").sort_by(&:to_s).each { |file| require file }

begin
  ActiveRecord::Migration.maintain_test_schema!
rescue ActiveRecord::PendingMigrationError => e
  abort e.to_s.strip
end

RSpec.configure do |config|
  config.fixture_paths = [ Rails.root.join("spec/fixtures") ]
  config.use_transactional_fixtures = true
  config.infer_spec_type_from_file_location!
  config.filter_rails_from_backtrace!

  config.include FactoryBot::Syntax::Methods
  config.include ActiveJob::TestHelper
  config.include ActiveSupport::Testing::TimeHelpers
end

Shoulda::Matchers.configure do |config|
  config.integrate do |with|
    with.test_framework :rspec
    with.library :rails
  end
end
