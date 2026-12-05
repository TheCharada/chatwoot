# frozen_string_literal: true

require_relative 'boot'

require 'rails/all'

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

## Load the specific APM agent
# We rely on DOTENV to load the environment variables
# We need these environment variables to load the specific APM agent
Dotenv::Rails.load
require 'datadog' if ENV.fetch('DD_TRACE_AGENT_URL', false).present?
require 'elastic-apm' if ENV.fetch('ELASTIC_APM_SECRET_TOKEN', false).present?
require 'scout_apm' if ENV.fetch('SCOUT_KEY', false).present?

if ENV.fetch('NEW_RELIC_LICENSE_KEY', false).present?
  require 'newrelic-sidekiq-metrics'
  require 'newrelic_rpm'
end

if ENV.fetch('SENTRY_DSN', false).present?
  require 'sentry-ruby'
  require 'sentry-rails'
  require 'sentry-sidekiq'
end

# heroku autoscaling
if ENV.fetch('JUDOSCALE_URL', false).present?
  require 'judoscale-rails'
  require 'judoscale-sidekiq'
end

module Chatwoot
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 7.0

    # Rails 7.1 defaults: enable parameter-filter compilation independently
    # of persisted formats, encryption and transaction behavior.
    config.precompile_filter_parameters = true
    config.action_dispatch.debug_exception_log_level = :error

    # Rails 7.1 loading and diagnostics. Keep Zeitwerk responsible for loading
    # application constants; explicit requires should use absolute paths.
    config.add_autoload_paths_to_load_path = false
    config.active_record.query_log_tags_format = :sqlcommenter
    config.log_file_size = 100 * 1024 * 1024 if Rails.env.local?

    # Rails 7.1 HTML parsing and response headers. Preserve controller-level
    # iframe exceptions for widgets and embedded help centers.
    require 'action_view/helpers'
    config.dom_testing_default_html_version = defined?(Nokogiri::HTML5) ? :html5 : :html4
    config.action_view.sanitizer_vendor = Rails::HTML::Sanitizer.best_supported_vendor
    config.action_text.sanitizer_vendor = Rails::HTML::Sanitizer.best_supported_vendor
    config.action_dispatch.default_headers = {
      'X-Frame-Options' => 'SAMEORIGIN',
      'X-XSS-Protection' => '0',
      'X-Content-Type-Options' => 'nosniff',
      'X-Permitted-Cross-Domain-Policies' => 'none',
      'Referrer-Policy' => 'strict-origin-when-cross-origin'
    }

    # Rails 7.1 record protection: reject writes to persisted readonly attributes.
    config.active_record.raise_on_assign_to_attr_readonly = true
    config.active_record.generate_secure_token_on = :initialize
    config.active_record.run_after_transaction_callbacks_in_order_defined = true
    config.active_record.before_committed_on_all_records = true

    # Require explicit coders for serialized attributes, without changing their
    # existing persisted formats or encryption settings.
    config.active_record.default_column_serializer = nil

    # Rails 7.1 validation defaults. Reject invalid cache lifetimes instead
    # of silently discarding them. SQLite is not used by this application.
    config.active_support.raise_on_invalid_cache_expiration_time = true
    config.active_support.cache_format_version = 7.1
    config.active_record.marshalling_format_version = 7.1

    # Prefer JSON for signed/encrypted messages while accepting legacy Marshal.
    # Serialize message content and metadata together, retaining legacy readers.
    config.active_support.message_serializer = :json_allow_marshal
    config.active_support.use_message_serializer_for_metadata = true
    config.active_record.sqlite3_adapter_strict_strings_by_default = true

    # Event payloads and label rollback state depend on per-instance change
    # tracking. Retain the existing commit/rollback instance selection until
    # multi-instance transaction paths have been audited.
    config.active_record.run_commit_callbacks_on_first_saved_instances_in_transaction = true

    # Preserve association presence checks on every save. Several core tables
    # lack database foreign keys; relaxing the check needs a separate integrity audit.
    config.active_record.belongs_to_required_validates_foreign_key = true

    config.rails_i18n.enabled_modules = [:pluralization]

    config.eager_load_paths << Rails.root.join('lib')
    config.eager_load_paths << Rails.root.join('enterprise/lib')
    config.eager_load_paths << Rails.root.join('enterprise/listeners')
    # rubocop:disable Rails/FilePath
    config.eager_load_paths += Dir["#{Rails.root}/enterprise/app/**"]
    # rubocop:enable Rails/FilePath
    # Add enterprise views to the view paths
    config.paths['app/views'].unshift('enterprise/app/views')

    # Load enterprise initializers alongside standard initializers
    enterprise_initializers = Rails.root.join('enterprise/config/initializers')
    Dir[enterprise_initializers.join('**/*.rb')].each { |f| require f } if enterprise_initializers.exist?

    # Settings in config/environments/* take precedence over those specified here.
    # Application configuration can go into files in config/initializers
    # -- all .rb files in that directory are automatically loaded after loading
    # the framework and any gems in your application.
    config.generators.javascripts = false
    config.generators.stylesheets = false

    # Custom chatwoot configurations
    config.x = config_for(:app).with_indifferent_access

    # https://stackoverflow.com/questions/72970170/upgrading-to-rails-6-1-6-1-causes-psychdisallowedclass-tried-to-load-unspecif
    # https://discuss.rubyonrails.org/t/cve-2022-32224-possible-rce-escalation-bug-with-serialized-columns-in-active-record/81017
    # FIX ME : fixes breakage of installation config. we need to migrate.
    config.active_record.yaml_column_permitted_classes = [ActiveSupport::HashWithIndifferentAccess]

    # Disable PDF/video preview generation as we don't use them
    config.active_storage.previewers = []

    # Preserve existing derived encryption keys, including deterministic
    # ciphertext lookups, across framework defaults upgrades. Changing the
    # digest requires a separately rehearsed key/data migration.
    config.active_record.encryption.hash_digest_class = OpenSSL::Digest::SHA1
    config.active_record.encryption.support_sha1_for_non_deterministic_encryption = true

    # Active Record Encryption configuration
    # Required for MFA/2FA features - skip if not using encryption
    if ENV['ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY'].present?
      config.active_record.encryption.primary_key = ENV['ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY']
      config.active_record.encryption.deterministic_key = ENV.fetch('ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY', nil)
      config.active_record.encryption.key_derivation_salt = ENV.fetch('ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT', nil)
      # TODO: Remove once encryption is mandatory and legacy plaintext is migrated.
      config.active_record.encryption.support_unencrypted_data = true
      # Extend deterministic queries so they match both encrypted and plaintext rows
      config.active_record.encryption.extend_queries = true
      # Store a per-row key reference to support future key rotation
      config.active_record.encryption.store_key_references = true
    end
  end

  def self.config
    @config ||= Rails.configuration.x
  end

  def self.redis_ssl_verify_mode
    # Introduced this method to fix the issue in heroku where redis connections fail for redis 6
    # ref: https://github.com/chatwoot/chatwoot/issues/2420
    #
    # unless the redis verify mode is explicitly specified as none, we will fall back to the default 'verify peer'
    # ref: https://www.rubydoc.info/stdlib/openssl/OpenSSL/SSL/SSLContext#DEFAULT_PARAMS-constant
    ENV['REDIS_OPENSSL_VERIFY_MODE'] == 'none' ? OpenSSL::SSL::VERIFY_NONE : OpenSSL::SSL::VERIFY_PEER
  end

  def self.encryption_configured?
    # TODO: Once Active Record encryption keys are mandatory (target 3-4 releases out),
    # remove this guard and assume encryption is always enabled.
    # Check if proper encryption keys are configured
    # MFA/2FA features should only be enabled when proper keys are set
    ENV['ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY'].present? &&
      ENV['ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY'].present? &&
      ENV['ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT'].present?
  end

  def self.mfa_enabled?
    encryption_configured?
  end
end
