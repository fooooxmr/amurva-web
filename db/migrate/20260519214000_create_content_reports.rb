# frozen_string_literal: true

# Public form for notice-and-takedown reports (DSA Art. 16 / DMCA / 149-ФЗ).
# Reports must be retained for transparency reporting and DSA Art. 24(5).
class CreateContentReports < ActiveRecord::Migration[8.1]
  def change
    create_table :content_reports, id: :string, primary_key: :public_id do |t|
      t.string :category,        null: false # csam | terrorism | hate | harassment | dmca | other
      t.text   :description,     null: false
      t.string :target_locator   # anon_id of offender, conversation_id, or URL
      t.datetime :incident_at
      t.boolean :good_faith,     null: false, default: false
      t.string :contact_email
      t.string :reporter_ip_hash # SHA-256(ip + daily salt) for abuse-of-form detection
      t.string :reporter_country # ISO-3166-1 alpha-2 (Cloudflare CF-IPCountry)
      t.string :status,          null: false, default: "received" # received | in_review | actioned | dismissed
      t.text   :resolution_note
      t.datetime :resolved_at

      t.timestamps
    end

    add_index :content_reports, :category
    add_index :content_reports, :status
    add_index :content_reports, :created_at
    add_index :content_reports, :reporter_ip_hash
  end
end
