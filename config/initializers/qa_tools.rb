# frozen_string_literal: true

# QA test kit toggle. Adds the `/qa/*` routes and `[QA]` buttons that simplify
# manual regression (e.g. pair the current user with a fake peer to test chat
# safety actions without opening a second browser tab).
#
# NEVER enable in production. The kit creates synthetic users, ignores normal
# matchmaking rules and exposes admin-adjacent affordances.
Rails.application.config.x.qa_tools_enabled = Rails.env.development? || Rails.env.test?

# Ephemeral admin password used by `Qa::SessionsController#login_admin`. Rotated
# on every boot so a stale hardcoded value cannot leak between processes/envs.
# Only consumed by QA-only routes that are themselves gated behind
# `qa_tools_enabled` and an explicit production short-circuit.
Rails.application.config.x.qa_admin_password = SecureRandom.hex(16)
