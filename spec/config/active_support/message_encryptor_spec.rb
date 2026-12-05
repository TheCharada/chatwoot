require 'rails_helper'

RSpec.describe ActiveSupport::MessageEncryptor do
  let(:secret) { SecureRandom.random_bytes(32) }
  let(:legacy_encryptor) { described_class.new(secret, cipher: 'aes-256-gcm', serializer: :marshal) }
  let(:current_encryptor) { described_class.new(secret, cipher: 'aes-256-gcm') }

  it 'preserves JSON strings used by Redis secure storage across serializers' do
    payload = { 'state' => 'example', 'account_id' => 123 }.to_json
    legacy_message = legacy_encryptor.encrypt_and_sign(payload)
    current_message = current_encryptor.encrypt_and_sign(payload)

    expect(current_encryptor.decrypt_and_verify(legacy_message)).to eq(payload)
    expect(legacy_encryptor.decrypt_and_verify(current_message)).to eq(payload)
  end

  it 'rejects a tampered encrypted message' do
    message = current_encryptor.encrypt_and_sign('example')

    expect { current_encryptor.decrypt_and_verify("#{message}invalid") }.to raise_error(described_class::InvalidMessage)
  end
end
