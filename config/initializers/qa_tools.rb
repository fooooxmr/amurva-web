# frozen_string_literal: true

# QA test kit toggle. Adds the `/qa/*` routes and `[QA]` buttons that simplify
# manual regression (e.g. pair the current user with a fake peer to test chat
# safety actions without opening a second browser tab).
#
# NEVER enable in production. The kit creates synthetic users, ignores normal
# matchmaking rules and exposes admin-adjacent affordances.
Rails.application.config.x.qa_tools_enabled = Rails.env.development? || Rails.env.test?
