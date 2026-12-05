require 'rails_helper'

RSpec.describe ActiveSupport::ParameterFilter do
  let(:filter) { described_class.new(Rails.application.env_config.fetch('action_dispatch.parameter_filter')) }

  it 'precompiles the configured filters' do
    expect(Rails.application.config.precompile_filter_parameters).to be true
    expect(Rails.application.env_config.fetch('action_dispatch.parameter_filter')).to all(be_a(Regexp))
  end

  it 'continues to redact credentials and MFA parameters' do
    filtered = filter.filter(
      password: 'example',
      access_token: 'example',
      reset_password_token: 'example',
      otp_code: 'example',
      backup_code: 'example',
      profile: { api_key: 'example' }
    )

    expect(filtered).to eq(
      password: '[FILTERED]',
      access_token: '[FILTERED]',
      reset_password_token: '[FILTERED]',
      otp_code: '[FILTERED]',
      backup_code: '[FILTERED]',
      profile: { api_key: '[FILTERED]' }
    )
  end

  it 'preserves the existing website token exception and ordinary parameters' do
    expect(filter.filter(website_token: 'widget-example', name: 'Example', confirmation_token: 'secret-example')).to eq(
      website_token: 'widget-example',
      name: 'Example',
      confirmation_token: '[FILTERED]'
    )
  end
end
