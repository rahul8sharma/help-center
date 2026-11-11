# Drives the real embed path in headless Chrome: demo host page (:3101) -> loader.js ->
# iframe (:3100). Needs servers.sh start and seeded data.
# Usage: bundle exec ruby .claude/skills/run-app/scripts/widget_smoke.rb [OUT_DIR] [QUESTION]
require "ferrum"
require "fileutils"
require "cgi"

out = ARGV[0] || "tmp/screenshots"
question = ARGV[1] || "how do I download bill of lading"
FileUtils.mkdir_p(out)
slug = ENV.fetch("SLUG", "oneview")
key, color = `bin/rails runner 'p = Project.find_by!(slug: "#{slug}"); print p.widget_key, " ", p.brand_color'`.split
abort "No widget key for #{slug} (run bin/rails db:seed)" if key.to_s.empty?

root = "document.getElementById('help-center-widget')?.shadowRoot"
results = {}
browser = Ferrum::Browser.new(timeout: 15, window_size: [ 1280, 900 ])
begin
  browser.go_to("http://localhost:3101/?key=#{key}&color=#{CGI.escape(color)}&as=/v2/shop")
  sleep 1
  results["launcher mounted"] = browser.evaluate("!!#{root}?.querySelector('.launcher')")
  browser.evaluate("#{root}.querySelector('.launcher').click()")
  sleep 2
  frame = browser.frames.find { |f| f.url.to_s.include?("/widget/#{key}") }
  results["iframe loaded"] = !frame.nil?
  results["suggested for /v2/shop"] = frame&.body.to_s.include?("Suggested for this page")
  frame.at_css("input[name='message[body]']").focus.type(question, :enter)
  sleep 2
  frame = browser.frames.find { |f| f.url.to_s.include?("/widget/#{key}/conversation") }
  results["bot answered"] = frame&.body.to_s.include?("Here are some articles") || frame&.body.to_s.include?("couldn't find")
  browser.screenshot(path: File.join(out, "widget_desktop.png"))
  browser.resize(width: 390, height: 800)
  sleep 0.5
  results["mobile full screen"] = browser.evaluate("#{root}.querySelector('.panel').getBoundingClientRect().width") == 390
  browser.screenshot(path: File.join(out, "widget_mobile.png"))
  browser.evaluate("#{root}.querySelector('.close').click()")
  results["closes"] = browser.evaluate("!document.getElementById('help-center-widget').classList.contains('open')")
ensure
  browser.quit
end

results.each { |check, ok| puts "#{ok ? 'PASS' : 'FAIL'}  #{check}" }
puts "screenshots: #{out}/widget_desktop.png, #{out}/widget_mobile.png"
exit(results.values.all? ? 0 : 1)
