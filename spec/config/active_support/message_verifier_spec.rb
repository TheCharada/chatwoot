require 'rails_helper'

RSpec.describe ActiveSupport::MessageVerifier do
  let(:secret) { SecureRandom.hex(32) }
  let(:legacy_verifier) { described_class.new(secret, serializer: :marshal) }
  let(:current_verifier) { described_class.new(secret) }
  let(:value) { { 'account_id' => 123, 'state' => 'example' } }

  it 'writes JSON by default' do
    token = current_verifier.generate(value)
    serialized = Base64.strict_decode64(token.split('--').first)

    expect(JSON.parse(serialized)).to eq(value)
    expect(ActiveSupport::Messages::Codec.default_serializer).to eq(:json_allow_marshal)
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

  it 'preserves signed global ID lookup across serializers' do
    account = create(:account)
    signing_key = Rails.application.key_generator.generate_key('signed_global_ids')
    legacy = GlobalID::Verifier.new(signing_key, serializer: :marshal)
    current = SignedGlobalID.verifier
    legacy_token = account.to_sgid(for: 'onboarding', verifier: legacy, expires_in: 15.minutes).to_s
    current_token = account.to_sgid(for: 'onboarding', verifier: current, expires_in: 15.minutes).to_s

    expect(GlobalID::Locator.locate_signed(legacy_token, for: 'onboarding', verifier: current)).to eq(account)
    expect(GlobalID::Locator.locate_signed(current_token, for: 'onboarding', verifier: legacy)).to eq(account)
    expect(GlobalID::Locator.locate_signed(legacy_token, for: 'other', verifier: current)).to be_nil
  end
end
