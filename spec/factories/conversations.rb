# frozen_string_literal: true

FactoryBot.define do
  factory :conversation do
    mood { "talk" }
    peer_a_anon_id { ULID.generate }
    peer_b_anon_id { ULID.generate }

    after(:build) do |c|
      if c.peer_a_anon_id == c.peer_b_anon_id
        loop do
          nid = ULID.generate
          next if nid == c.peer_a_anon_id

          c.peer_b_anon_id = nid
          break
        end
      end

      smaller, larger = [ c.peer_a_anon_id, c.peer_b_anon_id ].minmax
      c.peer_a_anon_id = smaller
      c.peer_b_anon_id = larger
    end
  end
end
