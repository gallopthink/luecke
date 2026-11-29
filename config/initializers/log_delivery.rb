# Delivery method for installations without SMTP: the mail goes to the application log (info) instead of nowhere, so a
# password-reset link can be read by the operator. ActionMailer's :test method only collects mails in memory.
class LogDelivery
  def initialize(_settings = {}); end

  def deliver!(mail)
    Rails.logger.info("[mail] to=#{Array(mail.to).join(',')} subject=#{mail.subject.inspect}\n#{mail.body}")
  end
end

ActionMailer::Base.add_delivery_method :log, LogDelivery
