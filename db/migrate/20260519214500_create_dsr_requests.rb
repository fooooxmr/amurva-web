# frozen_string_literal: true

# Public form for Data Subject Requests (GDPR Art. 15-22, FZ-152 ст. 14,
# CCPA §1798.100-130, LGPD Art. 18). Deadlines are tracked per jurisdiction.
class CreateDsrRequests < ActiveRecord::Migration[8.1]
  def change
    create_table :dsr_requests, id: :string, primary_key: :public_id do |t|
      t.string :request_type,    null: false # access | erasure | portability | restriction | objection | other
      t.string :jurisdiction,    null: false # eu | uk | ru | by | us_ca | br | other
      t.string :anon_id          # if known, helps authenticate
      t.text   :description,     null: false
      t.string :contact_email,   null: false # required to respond
      t.string :requester_ip_hash
      t.string :requester_country
      t.datetime :deadline_at,   null: false # computed from jurisdiction
      t.string :status,          null: false, default: "received" # received | acknowledged | in_progress | completed | rejected
      t.text   :resolution_note
      t.datetime :resolved_at

      t.timestamps
    end

    add_index :dsr_requests, :status
    add_index :dsr_requests, :deadline_at
    add_index :dsr_requests, :created_at
    add_index :dsr_requests, :requester_ip_hash
  end
end
