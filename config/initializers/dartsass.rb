Rails.application.config.dartsass.builds = {
  "application.scss" => "application.css",
  "help_center.scss" => "help_center.css",
  "widget.scss" => "widget.css"
}

# Bootstrap 5.3 still uses @import and global Sass functions; keep its warnings out of every build.
Rails.application.config.dartsass.build_options += [ "--quiet-deps", "--silence-deprecation=import,global-builtin,color-functions" ]
