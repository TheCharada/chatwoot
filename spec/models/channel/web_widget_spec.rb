# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Channel::WebWidget do
  describe 'secure tokens' do
    it 'generates tokens on initialization and preserves them on save' do
      widget = described_class.new(account: create(:account), website_url: 'https://example.com')
      tokens = [widget.website_token, widget.hmac_token]

      expect(tokens).to all(match(/\A[1-9A-HJ-NP-Za-km-z]{24}\z/))
      widget.save!
      expect([widget.reload.website_token, widget.hmac_token]).to eq(tokens)
    end

    it 'preserves explicitly supplied tokens' do
      widget = described_class.new(account: create(:account), website_url: 'https://example.com',
                                  website_token: 'explicit-website-token', hmac_token: 'explicit-hmac-token')
      widget.save!

      expect(widget.reload.website_token).to eq('explicit-website-token')
      expect(widget.hmac_token).to eq('explicit-hmac-token')
    end
  end

  context 'when
  web widget channel' do
    let!(:channel_widget) { create(:channel_widget) }

    it 'pre chat options' do
      expect(channel_widget.pre_chat_form_options['pre_chat_message']).to eq 'Share your queries or comments here.'
      expect(channel_widget.pre_chat_form_options['pre_chat_fields'].length).to eq 3
    end
  end
end
