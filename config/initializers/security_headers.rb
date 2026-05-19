# frozen_string_literal: true

# Default response headers covering common attack surfaces. CSP itself is
# configured separately in `content_security_policy.rb`.
Rails.application.config.action_dispatch.default_headers.merge!(
  # Disable interest-cohort + browsing-topics; deny all browser APIs we don't
  # actively use, in case a third-party SDK is added in the future.
  "Permissions-Policy" => [
    "accelerometer=()",
    "ambient-light-sensor=()",
    "autoplay=()",
    "battery=()",
    "browsing-topics=()",
    "camera=()",
    "display-capture=()",
    "document-domain=()",
    "encrypted-media=()",
    "fullscreen=(self)",
    "gamepad=()",
    "geolocation=()",
    "gyroscope=()",
    "interest-cohort=()",
    "keyboard-map=()",
    "magnetometer=()",
    "microphone=()",
    "midi=()",
    "payment=()",
    "picture-in-picture=()",
    "publickey-credentials-get=()",
    "screen-wake-lock=()",
    "serial=()",
    "speaker-selection=()",
    "sync-xhr=()",
    "usb=()",
    "web-share=()",
    "xr-spatial-tracking=()"
  ].join(", "),

  # Don't leak full referrer cross-origin; same-origin gets the full path.
  "Referrer-Policy" => "strict-origin-when-cross-origin",

  # No MIME-sniffing.
  "X-Content-Type-Options" => "nosniff",

  # No embedding in frames (clickjacking).
  "X-Frame-Options" => "DENY",

  # Cross-origin isolation (lightweight version; we don't use SharedArrayBuffer
  # so we omit COEP to avoid breaking embeds we may need).
  "Cross-Origin-Opener-Policy"   => "same-origin",
  "Cross-Origin-Resource-Policy" => "same-origin",

  # Disable DNS prefetch — we don't have third-party hosts to warm up, and
  # prefetching can leak browsing history to DNS resolvers.
  "X-DNS-Prefetch-Control" => "off"
)
