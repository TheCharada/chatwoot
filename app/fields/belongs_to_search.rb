require 'administrate/field/belongs_to'

# Only render the current association. Search results are fetched from the
# authenticated Super Admin index instead of loading the entire related table.
class BelongsToSearch < Administrate::Field::BelongsTo
  def associated_resource_options
    return [] unless data

    [[display_candidate_resource(data), selected_option]]
  end
end
