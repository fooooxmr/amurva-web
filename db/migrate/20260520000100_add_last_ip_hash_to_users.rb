# frozen_string_literal: true

# Add IP-hash tracking to users for admin IP-ban.
#
# We deliberately do NOT store the raw IP address — that would conflict
# with Amurva's safe-anonymity stance. Instead we store an HMAC-SHA256
# hash (server-side secret), which:
#   1. lets admin block a malicious IP via Redis set `block:ip_hash:{hash}`,
#   2. doesn't let admins read the actual IP from the DB (it's not even
#      reversible with the secret if you don't have the source IP).
#
# Index supports admin investigation: "show me all users with the same
# IP-hash as this one" — useful when one person rotates accounts to
# evade bans.
class AddLastIpHashToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :last_ip_hash, :string, limit: 64
    add_index :users, :last_ip_hash, where: "last_ip_hash IS NOT NULL"
  end
end
