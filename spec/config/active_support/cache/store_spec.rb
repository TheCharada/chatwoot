require 'rails_helper'

RSpec.describe ActiveSupport::Cache::Store do
  let(:store) { ActiveSupport::Cache::MemoryStore.new }

  it 'rejects negative relative expiration times' do
    expect { store.write('example', 'value', expires_in: -1.second) }.to raise_error(ArgumentError, /cannot be negative/)
    expect(store.read('example')).to be_nil
  end

  it 'rejects expiration timestamps in the past' do
    expect { store.write('example', 'value', expires_at: 1.minute.ago) }.to raise_error(ArgumentError, /cannot be negative/)
    expect(store.read('example')).to be_nil
  end

  it 'preserves normal expiration behavior' do
    freeze_time do
      store.write('example', 'value', expires_in: 1.minute)
      expect(store.read('example')).to eq('value')
      travel 2.minutes
      expect(store.read('example')).to be_nil
    end
  end
end
