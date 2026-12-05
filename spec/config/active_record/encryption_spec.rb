require 'rails_helper'

RSpec.describe ActiveRecord::Encryption do
  it 'retains the existing encryption digest and SHA-1 compatibility policy' do
    expect(described_class.config.hash_digest_class).to eq(OpenSSL::Digest::SHA1)
    expect(Rails.application.config.active_record.encryption.support_sha1_for_non_deterministic_encryption).to be true
  end

  context 'with test encryption credentials' do
    let(:encryptor) { described_class.encryptor }
    let(:config) { described_class.config }
    let(:sha1_generator) { ActiveRecord::Encryption::KeyGenerator.new(hash_digest_class: OpenSSL::Digest::SHA1) }
    let(:sha256_generator) { ActiveRecord::Encryption::KeyGenerator.new(hash_digest_class: OpenSSL::Digest::SHA256) }

    before do
      skip('encryption keys missing; use fresh test credentials') unless Chatwoot.encryption_configured?
    end

    def provider(password, generator)
      ActiveRecord::Encryption::DerivedSecretKeyProvider.new(password, key_generator: generator)
    end

    it 'cannot decrypt ciphertext derived with the other digest using only one key scheme' do
      legacy = provider(config.primary_key, sha1_generator)
      modern = provider(config.primary_key, sha256_generator)
      legacy_message = encryptor.encrypt('legacy-secret', key_provider: legacy)
      modern_message = encryptor.encrypt('modern-secret', key_provider: modern)

      expect(encryptor.decrypt(legacy_message, key_provider: legacy)).to eq('legacy-secret')
      expect(encryptor.decrypt(modern_message, key_provider: modern)).to eq('modern-secret')
      expect { encryptor.decrypt(legacy_message, key_provider: modern) }.to raise_error(ActiveRecord::Encryption::Errors::Decryption)
      expect { encryptor.decrypt(modern_message, key_provider: legacy) }.to raise_error(ActiveRecord::Encryption::Errors::Decryption)
    end

    it 'reads a persisted legacy non-deterministic credential and writes with the existing key' do
      legacy = provider(config.primary_key, sha1_generator)
      ciphertext = encryptor.encrypt('legacy-smtp-secret', key_provider: legacy)
      channel = create(:channel_email, smtp_password: nil)
      sql = Channel::Email.sanitize_sql_array(['UPDATE channel_email SET smtp_password = ? WHERE id = ?', ciphertext, channel.id])
      Channel::Email.connection.execute(sql)

      expect(channel.reload.smtp_password).to eq('legacy-smtp-secret')

      channel.update!(smtp_password: 'updated-smtp-secret')
      stored = channel.reload.read_attribute_before_type_cast(:smtp_password)
      expect(encryptor.decrypt(stored, key_provider: legacy)).to eq('updated-smtp-secret')
    end

    it 'preserves deterministic ciphertext and database lookup for Telegram tokens' do
      legacy = provider(config.deterministic_key, sha1_generator)
      token = 'legacy-telegram-secret'
      ciphertext = encryptor.encrypt(token, key_provider: legacy, cipher_options: { deterministic: true })
      channel = create(:channel_telegram, bot_token: token)

      expect(channel.reload.read_attribute_before_type_cast(:bot_token)).to eq(ciphertext)
      expect(channel.bot_token).to eq(token)
      expect(Channel::Telegram.find_by(bot_token: token)).to eq(channel)
    end
  end
end
