# frozen_string_literal: true

if Rails.env.development?
  email = ENV.fetch("ADMIN_EMAIL", "admin@amurva.local")
  password = ENV.fetch("ADMIN_PASSWORD", "changeme-dev-only")

  AdminUser.find_or_create_by!(email: email) do |admin|
    admin.password = password
    admin.password_confirmation = password
  end

  puts "Admin: #{email} (password from ADMIN_PASSWORD or default changeme-dev-only)"
end
