# frozen_string_literal: true

module Anonymity
  # Encrypts flagged message bodies at rest (pet-MVP; key from credentials-derived salt).
  class MessageCipher
    def self.encrypt(plaintext)
      encryptor.encrypt_and_sign(plaintext.to_s)
    end

    def self.decrypt(ciphertext)
      encryptor.decrypt_and_verify(ciphertext.to_s)
    end

    def self.encryptor
      @encryptor ||= ActiveSupport::MessageEncryptor.new(derived_key)
    end

    def self.derived_key
      Rails.application.key_generator.generate_key("flagged_messages", ActiveSupport::MessageEncryptor.key_len)
    end

    private_class_method :encryptor, :derived_key
  end
end
