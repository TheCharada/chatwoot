require 'rails_helper'

RSpec.describe ActiveRecord::Marshalling do
  let(:record) { AccountUser.find(create(:account_user).id) }

  around do |example|
    previous_version = described_class.format_version
    example.run
  ensure
    described_class.format_version = previous_version
  end

  it 'uses the new format at boot' do
    expect(described_class.format_version).to eq(7.1)
  end

  [[6.1, 7.1], [7.1, 6.1]].each do |writer, reader|
    it "reads format #{writer} with format #{reader} configured" do
      record.account
      described_class.format_version = writer
      payload = Marshal.dump(record)
      described_class.format_version = reader

      # Only deserialize the trusted payload generated above within this test.
      restored = Marshal.load(payload) # rubocop:disable Security/MarshalLoad

      expect(restored).to be_a(AccountUser)
      expect(restored.attributes).to eq(record.attributes)
      expect(restored).to be_persisted
      expect(restored.association(:account)).to be_loaded
      expect(restored.account.id).to eq(record.account_id)
    end
  end
end
