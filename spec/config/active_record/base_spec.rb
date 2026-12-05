require 'rails_helper'

RSpec.describe ActiveRecord::Base do
  let(:record_class) do
    stub_const('FrameworkDefaultsRecord', Class.new(described_class))
    FrameworkDefaultsRecord.table_name = 'installation_configs'
    FrameworkDefaultsRecord
  end

  it 'retains association and commit instance compatibility' do
    expect(described_class.belongs_to_required_validates_foreign_key).to be true
    expect(described_class.run_commit_callbacks_on_first_saved_instances_in_transaction).to be true
  end

  it 'requires an explicit coder for serialized attributes' do
    expect { record_class.serialize(:serialized_value) }.to raise_error(ArgumentError, /missing keyword: :coder/)
  end

  it 'uses the last registered instance before commit and the first saved instance after commit' do
    record = record_class.create!(name: 'framework-defaults-original')
    before_commit_names = []
    after_commit_names = []
    record_class.before_commit { before_commit_names << name }
    record_class.after_commit { after_commit_names << name }

    record_class.transaction(requires_new: true) do
      record.update!(name: 'framework-defaults-first')
      record_class.find(record.id).update!(name: 'framework-defaults-last')
    end

    expect(record.reload.name).to eq('framework-defaults-last')
    expect(before_commit_names).to eq(['framework-defaults-last'])
    expect(after_commit_names).to eq(['framework-defaults-first'])
  end
end
