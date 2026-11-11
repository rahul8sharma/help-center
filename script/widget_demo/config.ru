# Serves the demo host page for every path (it rewrites its URL to portal paths like /v2/shop):
#   bundle exec puma -p 3101 script/widget_demo/config.ru
page = File.join(__dir__, "index.html")
run ->(_env) { [ 200, { "content-type" => "text/html; charset=utf-8" }, [ File.read(page) ] ] }
