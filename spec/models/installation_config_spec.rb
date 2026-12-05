# frozen_string_literal: true

require 'rails_helper'

RSpec.describe InstallationConfig do
  subject(:installation_config) { described_class.new(name: 'INSTALLATION_NAME') }

  it { is_expected.to validate_presence_of(:name) }

  describe 'serialized value persistence' do
    it 'round-trips nested values with indifferent access' do
      installation_config.value = { 'enabled' => true, 'limits' => [1, 2] }
      installation_config.save!

      expect(installation_config.reload.serialized_value).to be_a(ActiveSupport::HashWithIndifferentAccess)
      expect(installation_config.value[:enabled]).to be true
      expect(installation_config.value[:limits]).to eq([1, 2])
    end
  end

  describe 'new record defaults' do
    it 'initializes serialized_value with indifferent access' do
      expect(installation_config.serialized_value).to eq({}.with_indifferent_access)
    end

    it 'returns nil for value before assignment' do
      expect(installation_config.value).to be_nil
    end
  end
end
