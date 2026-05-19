# frozen_string_literal: true

# Be sure to restart your server when you modify this file.
#
# Application-wide Content Security Policy.
#
# Strategy:
# - `default_src 'self'` — only first-party content by default.
# - `script_src 'self' + nonce` — no inline scripts without a per-request nonce.
# - `style_src 'self' + nonce` — same for inline styles.
# - `connect_src` allows WebSocket back to our own host (ActionCable).
# - `font_src 'self' data:` — fonts self-hosted; `data:` covers icon fonts.
# - `img_src 'self' data: blob:` — `blob:` for canvas-based avatars/QR if added.
# - `frame-ancestors 'none'` — disallow embedding (clickjacking).
# - `object-src 'none'` — kill legacy Flash/PDF object embedding.
# - `report-to /csp-violation-report` for telemetry.
#
# In production we will start in report-only mode for one week (controlled by
# `CSP_REPORT_ONLY=1`), then flip to enforce.
Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src :self
    policy.base_uri    :self
    policy.font_src    :self, :data
    policy.img_src     :self, :data, :blob
    policy.object_src  :none
    policy.script_src  :self
    policy.style_src   :self
    policy.connect_src :self,
                       "wss://#{ENV.fetch('CANONICAL_HOST', 'maskchat.app')}",
                       "https://#{ENV.fetch('CANONICAL_HOST', 'maskchat.app')}"
    policy.frame_ancestors :none
    policy.form_action :self
    policy.upgrade_insecure_requests true if Rails.env.production?
    policy.report_uri "/csp-violation-report"
  end

  # Nonces for inline <script>/<style> emitted by Rails helpers (CSRF meta,
  # Turbo). Browsers compare the nonce against the policy.
  config.content_security_policy_nonce_generator = ->(_req) { SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[script-src style-src]

  # Report-only mode is controlled via ENV so we can flip after the warm-up
  # period without a code change. Off by default; enable in staging until
  # the report stream is empty.
  config.content_security_policy_report_only = ENV["CSP_REPORT_ONLY"] == "1"
end
