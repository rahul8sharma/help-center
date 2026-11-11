class ApplicationMailer < ActionMailer::Base
  default from: ENV.fetch("MAILER_FROM", "Help Center <no-reply@help-center.localhost>")
  layout "mailer"
end
