# frozen_string_literal: true

require "rails_helper"

RSpec.describe Messages::PersistentReaperJob, type: :job do
  let(:conversation) { create(:conversation) }

  def make_message(body:, expires_at: nil, deleted_at: nil)
    create(
      :persistent_message,
      conversation: conversation,
      plain: body,
      expires_at: expires_at,
      deleted_at: deleted_at
    )
  end

  it "удаляет тело сообщений с истёкшим expires_at" do
    expired = make_message(body: "old secret", expires_at: 2.minutes.ago)
    fresh   = make_message(body: "still fresh", expires_at: 1.hour.from_now)
    forever = make_message(body: "kept",        expires_at: nil)

    reaped = described_class.new.perform

    expect(reaped).to eq(1)
    expect(expired.reload.body_ciphertext).to be_nil
    expect(expired.deleted_at).to be_present
    expect(fresh.reload.body_ciphertext).to be_present
    expect(forever.reload.body_ciphertext).to be_present
  end

  it "идемпотентен: повторный прогон не трогает уже обработанные строки" do
    already_dead_at = 1.day.ago.change(usec: 0)
    already = make_message(body: "x", expires_at: 2.hours.ago, deleted_at: already_dead_at)

    reaped = described_class.new.perform

    expect(reaped).to eq(0)
    expect(already.reload.deleted_at.to_i).to eq(already_dead_at.to_i)
  end

  it "оставляет строку (placeholder) — id и conversation не пропадают" do
    expired = make_message(body: "to reap", expires_at: 1.minute.ago)

    expect { described_class.new.perform }
      .not_to change { PersistentMessage.where(id: expired.id).count }
  end
end
