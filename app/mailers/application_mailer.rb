class ApplicationMailer < ActionMailer::Base
  default from: -> { ENV.fetch("MAIL_FROM", "Lücke <no-reply@localhost>") }
  layout "mailer"
end
