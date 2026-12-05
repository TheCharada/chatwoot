require 'rails_helper'

RSpec.describe ActiveSupport::Cache::RedisCacheStore do
  let(:redis) { MockRedis.new }
  let(:legacy_store) { store_for_format(7.0) }
  let(:current_store) { store_for_format(7.1) }

  def store_for_format(version)
    previous_version = ActiveSupport::Cache.format_version
    ActiveSupport::Cache.format_version = version
    described_class.new(redis: redis, pool: false)
  ensure
    ActiveSupport::Cache.format_version = previous_version
  end

  it 'uses the new cache format at boot' do
    expect(ActiveSupport::Cache.format_version).to eq(7.1)
  end

  it 'reads legacy entries using the new format configuration' do
    value = { 'count' => 5, 'payload' => 'a' * 4096 }
    legacy_store.write('legacy', value, compress_threshold: 32, version: 'v1')

    expect(current_store.read('legacy', version: 'v1')).to eq(value)
    expect(current_store.read('legacy', version: 'v2')).to be_nil
  end

  it 'reads new entries using the legacy format configuration' do
    value = { 'count' => 7, 'payload' => 'b' * 4096 }
    current_store.write('current', value, compress_threshold: 32, version: 'v1')

    expect(legacy_store.read('current', version: 'v1')).to eq(value)
    expect(legacy_store.read('current', version: 'v2')).to be_nil
  end

  it 'reads new string entries using the legacy format configuration' do
    current_store.write('text', 'Olá, Chatwoot')

    expect(legacy_store.read('text')).to eq('Olá, Chatwoot')
  end

  it 'retains expiration across both format configurations' do
    freeze_time do
      legacy_store.write('legacy', 'old', expires_in: 1.minute)
      current_store.write('current', 'new', expires_in: 1.minute)

      expect(current_store.read('legacy')).to eq('old')
      expect(legacy_store.read('current')).to eq('new')
      travel 2.minutes
      expect(current_store.read('legacy')).to be_nil
      expect(legacy_store.read('current')).to be_nil
    end
  end

  it 'shares Rack::Attack counters across format configurations' do
    legacy_cache = Rack::Attack::Cache.new(store: legacy_store)
    current_cache = Rack::Attack::Cache.new(store: current_store)

    freeze_time do
      expect(legacy_cache.count('format-check', 60)).to eq(1)
      expect(current_cache.count('format-check', 60)).to eq(2)
      expect(legacy_cache.count('format-check', 60)).to eq(3)
    end
  end
end
