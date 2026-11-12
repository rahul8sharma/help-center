# Per-request state. `actor` is who the audit log credits for changes made in this
# request (Actor); with none (seeds, the console, the widget), nothing is logged.
class Current < ActiveSupport::CurrentAttributes
  attribute :actor
end
