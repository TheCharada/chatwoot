# The association picker consumes this paginated, authorized collection.
json.resources resources do |resource|
  json.id resource.id
  json.dashboard_display_name @dashboard.display_resource(resource)
  json.email resource.email if resource.is_a?(User)
end
