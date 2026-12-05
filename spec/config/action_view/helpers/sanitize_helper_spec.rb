require 'rails_helper'

RSpec.describe ActionView::Helpers::SanitizeHelper do
  let(:sanitizer) { ActionView::Base.safe_list_sanitizer }

  it 'uses the Rails preferred sanitizer vendor' do
    expect(sanitizer).to be_a(Rails::HTML::Sanitizer.best_supported_vendor.safe_list_sanitizer)
    expect(ActionText::ContentHelper.sanitizer).to be_a(Rails::HTML::Sanitizer.best_supported_vendor.safe_list_sanitizer)
  end

  it 'preserves safe formatting while removing unsafe links and event handlers' do
    html = '<p><strong>Formatted</strong> <a href="https://example.com">Safe</a>' \
           '<a href="javascript:alert(1)">Unsafe</a><img src="/image.png" onerror="alert(1)"></p>'
    document = Nokogiri::HTML.fragment(sanitizer.sanitize(html))

    expect(document.at_css('strong').text).to eq('Formatted')
    expect(document.at_css('a[href="https://example.com"]').text).to eq('Safe')
    expect(document.css('a[href^="javascript:"]')).to be_empty
    expect(document.css('[onerror]')).to be_empty
  end
end
