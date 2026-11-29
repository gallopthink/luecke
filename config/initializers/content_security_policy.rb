# Strict CSP (docs/02-architecture.md 7.1 and 13.9). No inline styles in our markup; scripts only from 'self' plus the
# per-request nonce on the importmap tag and the inline theme script. style-src carries the nonce too: Turbo's ProgressBar
# appends one inline <style> and takes its nonce from <meta name="csp-nonce">, so there is no CSP console error and no 'unsafe-inline'.
Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src :self
    policy.script_src  :self
    policy.style_src   :self
    policy.img_src     :self, :data
    policy.font_src    :self
    policy.connect_src :self
    policy.object_src  :none
    policy.base_uri    :self
    policy.form_action :self
    policy.frame_ancestors :none
    policy.manifest_src :self
    policy.worker_src :self
  end

  config.content_security_policy_nonce_generator = ->(_request) { SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[script-src style-src]
end
