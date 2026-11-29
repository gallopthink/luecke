# Loads config/learning.yml and config/content.yml into Rails.configuration.x.learning / .content.
%i[learning content].each do |name|
  Rails.application.config.x.public_send("#{name}=", Rails.application.config_for(name))
end
