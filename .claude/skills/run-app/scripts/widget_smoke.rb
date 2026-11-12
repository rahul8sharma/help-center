# Drives the real embed path in headless Chrome: a page of the app stands in for the host site,
# gets the embed snippet injected (as a host's HTML would carry it), then loader.js -> iframe -> bot.
# The project's allowed origins must include http://localhost:3100 (the seeds do).
# Needs a running app (servers.sh start or bin/dev) and seeded data.
# Usage: bundle exec ruby .claude/skills/run-app/scripts/widget_smoke.rb [OUT_DIR] [QUESTION]
require "ferrum"
require "fileutils"

out = ARGV[0] || "tmp/screenshots"
question = ARGV[1] || "how do I download bill of lading"
FileUtils.mkdir_p(out)
slug = ENV.fetch("SLUG", "oneview")
key = `bin/rails runner 'print Project.find_by!(slug: "#{slug}").widget_key'`
abort "No widget key for #{slug} (run bin/rails db:seed)" if key.to_s.empty?

root = "document.getElementById('help-center-widget')?.shadowRoot"
results = {}
browser = Ferrum::Browser.new(timeout: 15, window_size: [ 1280, 900 ])
begin
  # The loader reports location.pathname, recorded as the conversation's page; pretend to be on a portal shop page.
  browser.go_to("http://localhost:3100/")
  browser.execute(<<~JS)
    history.replaceState(null, "", "/v2/shop");
    var script = document.createElement("script");
    script.src = "/widget/v1/loader.js";
    script.dataset.key = #{key.to_json};
    document.body.appendChild(script);
  JS
  sleep 1
  results["launcher mounted"] = browser.evaluate("!!#{root}?.querySelector('.launcher')")
  browser.evaluate("#{root}.querySelector('.launcher').click()")
  sleep 2
  # The messenger iframe; the popup check (/widget/KEY/popup) is an iframe too.
  frame = browser.frames.find { |f| f.url.to_s.include?("/widget/#{key}?") }
  results["iframe loaded"] = !frame.nil?
  results["collections listed"] = frame&.body.to_s.include?("Browse articles")
  frame.at_css("input[name='message[body]']").focus.type(question, :enter)
  sleep 2
  frame = browser.frames.find { |f| f.url.to_s.include?("/widget/#{key}/conversation") }
  # Article suggestions come at once; an AI agent's answer streams in (a local model takes a few seconds),
  # then the page refreshes to it with "Did that help?". A refresh replaces the frame, so look it up each time.
  answered = lambda do
    body = browser.frames.find { |f| f.url.to_s.include?("/widget/#{key}/conversation") }&.body.to_s
    body.include?("Here are some articles") || body.include?("couldn't find") || body.include?("Did that help?")
  end
  60.times { answered.call ? break : sleep(1) }
  results["bot answered"] = answered.call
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
