# frozen_string_literal: true

# E11.3 — после «delete for all» мы хотим обнулить `body_ciphertext`,
# чтобы по-настоящему стереть контент, но саму строку оставить как
# placeholder + якорь для reply-quote'ов.
class AllowNullBodyCiphertextOnPersistentMessages < ActiveRecord::Migration[8.0]
  def change
    change_column_null :persistent_messages, :body_ciphertext, true
  end
end
