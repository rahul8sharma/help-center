# Screenshots pages of the running app (servers.sh start) in headless Chrome.
# Usage: bundle exec ruby .claude/skills/run-app/scripts/screenshots.rb [options] PATH...
#   --out DIR        output directory (default tmp/screenshots)
#   --login          sign in first as SEED_ADMIN_EMAIL/SEED_ADMIN_PASSWORD (default admin@example.com/password)
#   --mobile         390x844 viewport instead of 1280x900
#   --dark           emulate prefers-color-scheme: dark
# Example: ... screenshots.rb --login --dark /oneview /oneview/search?q=cart /admin/projects/oneview
require "ferrum"
require "fileutils"
require "optparse"

options = { out: "tmp/screenshots", login: false, mobile: false, dark: false }
OptionParser.new do |o|
  o.on("--out DIR") { |v| options[:out] = v }
  o.on("--login") { options[:login] = true }
  o.on("--mobile") { options[:mobile] = true }
  o.on("--dark") { options[:dark] = true }
end.parse!
abort "Give at least one path, e.g. /oneview" if ARGV.empty?
FileUtils.mkdir_p(options[:out])

base = ENV.fetch("APP_URL", "http://localhost:3100")
browser = Ferrum::Browser.new(timeout: 15, window_size: options[:mobile] ? [ 390, 844 ] : [ 1280, 900 ])
begin
  if options[:dark]
    browser.page.command("Emulation.setEmulatedMedia", features: [ { name: "prefers-color-scheme", value: "dark" } ])
  end
  if options[:login]
    browser.go_to("#{base}/session/new")
    browser.at_css("#email_address").focus.type(ENV.fetch("SEED_ADMIN_EMAIL", "admin@example.com"))
    browser.at_css("#password").focus.type(ENV.fetch("SEED_ADMIN_PASSWORD", "password"), :enter)
    sleep 1
  end
  ARGV.each do |path|
    browser.go_to("#{base}#{path}")
    sleep 0.5
    name = path.gsub(/[^a-z0-9]+/i, "_").gsub(/\A_|_\z/, "")
    name = "root" if name.empty?
    file = File.join(options[:out], "#{name}#{'_mobile' if options[:mobile]}#{'_dark' if options[:dark]}.png")
    browser.screenshot(path: file, full: true)
    puts "#{browser.network.status || '?'}  #{path} -> #{file}"
  end
ensure
  browser.quit
end
