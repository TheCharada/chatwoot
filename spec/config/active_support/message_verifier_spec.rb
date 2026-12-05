require 'rails_helper'

RSpec.describe ActiveSupport::MessageVerifier do
  let(:secret) { SecureRandom.hex(32) }
  let(:legacy_verifier) { described_class.new(secret, serializer: :marshal, force_legacy_metadata_serializer: true) }
  let(:current_verifier) { described_class.new(secret) }
  let(:value) { { 'account_id' => 123, 'state' => 'example' } }

  it 'writes JSON by default' do
    token = current_verifier.generate(value)
    serialized = Base64.strict_decode64(token.split('--').first)

    expect(JSON.parse(serialized)).to eq(value)
    expect(ActiveSupport::Messages::Codec.default_serializer).to eq(:json_allow_marshal)
  end

  it 'writes content and metadata in one JSON envelope' do
    token = current_verifier.generate(value, purpose: 'oauth', expires_in: 1.minute)
    envelope = JSON.parse(Base64.strict_decode64(token.split('--').first)).fetch('_rails')

    expect(ActiveSupport::Messages::Metadata.use_message_serializer_for_metadata).to be true
    expect(envelope).to include('data' => value, 'pur' => 'oauth')
    expect(envelope.fetch('exp')).to be_present
    expect(envelope).not_to have_key('message')
  end

  it 'verifies legacy and current metadata envelopes in both directions' do
    legacy_token = legacy_verifier.generate(value, purpose: 'oauth', expires_in: 1.minute)
    current_token = current_verifier.generate(value, purpose: 'oauth', expires_in: 1.minute)

    expect(current_verifier.verify(legacy_token, purpose: 'oauth')).to eq(value)
    expect(legacy_verifier.verify(current_token, purpose: 'oauth')).to eq(value)
    expect(legacy_verifier.verified(current_token, purpose: 'other')).to be_nil
  end

  it 'verifies legacy and current payloads in both directions' do
    expect(current_verifier.verify(legacy_verifier.generate(value))).to eq(value)
    expect(legacy_verifier.verify(current_verifier.generate(value))).to eq(value)
  end

  it 'preserves purpose and expiration checks for both formats' do
    freeze_time do
      [legacy_verifier, current_verifier].each do |writer|
        token = writer.generate(value, purpose: 'oauth', expires_in: 1.minute)
        expect(current_verifier.verified(token, purpose: 'oauth')).to eq(value)
        expect(current_verifier.verified(token, purpose: 'other')).to be_nil
      end

      tokens = [legacy_verifier, current_verifier].map { |writer| writer.generate(value, expires_in: 1.minute) }
      travel 2.minutes
      expect(tokens.map { |token| current_verifier.verified(token) }).to eq([nil, nil])
    end
  end

  it 'rejects a tampered payload' do
    token = legacy_verifier.generate(value)
    expect(current_verifier.verified("#{token}invalid")).to be_nil
  end

  it 'preserves Active Storage signed payloads across metadata formats' do
    signing_key = Rails.application.key_generator.generate_key('ActiveStorage')
    legacy = described_class.new(signing_key, serializer: :marshal, force_legacy_metadata_serializer: true)
    current = ActiveStorage.verifier
    legacy_token = legacy.generate(123, purpose: :blob_id)
    current_token = current.generate(123, purpose: :blob_id)

    expect(current.verify(legacy_token, purpose: :blob_id)).to eq(123)
    expect(legacy.verify(current_token, purpose: :blob_id)).to eq(123)
    expect(current.verified(legacy_token, purpose: :other)).to be_nil
  end

  it 'preserves signed global ID lookup across serializers' do
    account = create(:account)
    signing_key = Rails.application.key_generator.generate_key('signed_global_ids')
    legacy = GlobalID::Verifier.new(signing_key, serializer: :marshal, force_legacy_metadata_serializer: true)
    current = SignedGlobalID.verifier
    legacy_token = account.to_sgid(for: 'onboarding', verifier: legacy, expires_in: 15.minutes).to_s
    current_token = account.to_sgid(for: 'onboarding', verifier: current, expires_in: 15.minutes).to_s

    expect(GlobalID::Locator.locate_signed(legacy_token, for: 'onboarding', verifier: current)).to eq(account)
    expect(GlobalID::Locator.locate_signed(current_token, for: 'onboarding', verifier: legacy)).to eq(account)
    expect(GlobalID::Locator.locate_signed(legacy_token, for: 'other', verifier: current)).to be_nil
  end
end
