# Rails 8.1.4.1: framework defaults migration

The framework version checkpoint is complete at `da307b8`: CE specs, lint,
dependency audit and AMD64/ARM64 builds passed; local functional smoke checks
passed. The application initially retained Rails 7.0 defaults; stage 6
consolidates the reviewed settings into Rails 7.1 defaults.

The actual defaults below are based on
[Rails 8.1.4.1 application configuration](https://github.com/rails/rails/blob/v8.1.4.1/railties/lib/rails/application/configuration.rb),
rather than assuming that every historical default still exists.

## Stage 1: Rails 7.1 logging

Enable parameter-filter precompilation and debug exception log level `:error`
independently. Preserve all filtering rules, including the existing
`website_token` exception. Add regression tests using the actual application
request filter. No schema, credential, serialization or queue format changes
are intended. Revert these two settings to undo this stage.

## Stage 2: Rails 7.1 loading and diagnostics

Disable adding application autoload paths to Ruby's `$LOAD_PATH` (Zeitwerk
continues to manage constants). Enable SQLCommenter formatting for query tags
without enabling query tagging itself. Adopt Rails' 100 MiB local log size
setting for the default logger; the explicitly configured development logger
continues to respect `LOG_SIZE` and is not changed. Production logging remains
unchanged. Validate boot, Rake tasks, worker startup and the CE suite.

The parameter-filter spec was moved to `spec/config/active_support/parameter_filter_spec.rb`
to match its described class and the RuboCop path rule; no filtering behavior changed.

## Stage 3: Rails 7.1 HTML and headers

Adopt Rails' preferred HTML sanitizer for Action View and Action Text, and
the HTML5 DOM testing parser when available. Match the Rails 7.1 default
response headers (remove the obsolete X-Download-Options header). Preserve
the existing per-controller widget and plain Help Center iframe exceptions.
Add regression specs for safe formatting, unsafe URI/handler removal,
default headers and embedding. Frontend DOMPurify and custom Markdown
renderers are unchanged.

## Stage 4a: Rails 7.1 readonly attributes

Enable `raise_on_assign_to_attr_readonly` so attempts to assign readonly
attributes of persisted integration hooks fail immediately rather than silently
changing only the in-memory value. The hook type is already initialized only
on creation and the API update action accepts only status and settings.

Explicitly retain `belongs_to_required_validates_foreign_key = true`.
Core tables including account_users lack database foreign-key constraints.
The Rails 7.1 optimized presence check skips unchanged non-null foreign keys,
so enabling it without an integrity audit could allow updates to orphaned
records. Treat that setting as a deliberate compatibility override rather
than implicitly enabling it with a future load_defaults bump.

The complete CE suite exposed Shopify reconnection paths that reassigned
the readonly app_id even when its value was unchanged. Keep app_id in the
creation path only; existing hooks receive mutable credentials, status,
reference and settings. Retain the generation checks and row locking.
The existing callback request specs cover both retained-hook reconnection
flows.

## Stage 4b: Rails 7.1 secure token initialization

Set `generate_secure_token_on = :initialize` to generate missing secure tokens
when a new model instance is initialized rather than just before insertion.
Rails guards the callback with `new_record?` and checks whether the token
already has a value. Existing persisted tokens are not rotated by this
setting. The application's explicit password-change rotation and webhook
secret regeneration logic remain unchanged. Validate widget and webhook
tokens, explicitly supplied values, API access and pubsub authentication,
including encrypted webhook secrets with test-only encryption keys.

## Stage 4c: Rails 7.1 transaction callback order

Enable `run_after_transaction_callbacks_in_order_defined`. Preserve known
application-level ordering dependencies explicitly: load trigger-generated
conversation identifiers before dispatch, retain assignment activity before
assignment events, invalidate agent visibility and create notification settings
before AGENT_ADDED, retain company handling and IP lookup before contact events,
publish notification creation before delivery, and reindex messages before
their application callbacks. Where callbacks must precede earlier included
concerns, use the Rails 7.1 `prepend: true` option for transactional callbacks.
The grouped conversation-creation callback does not depend on registration
order for its identifier initialization.

The new spec captures identifiers at dispatch time rather than inspecting a
mutable conversation object only after all callbacks finish. Test the model,
listener, API and background job flows with the full CE suite. The global
default also affects callbacks installed by dependencies; their order must
be validated in integration tests, especially attachment and search handling.
Keep the first-saved-instance and before-commit deduplication settings
unchanged pending separate transaction tests.

## Stage 4d: Rails 7.1 before-commit callback selection

Enable `before_committed_on_all_records`. Rails 8.1.4.1 deduplicates
before-commit callbacks by record identity and selects the last registered
instance of each record, rather than the first equal instance. This does not
cause callbacks to run on every Ruby object for the same database row.

Retain `run_commit_callbacks_on_first_saved_instances_in_transaction = true`
explicitly for after-commit and after-rollback callbacks. Conversation
assignment and event payloads depend on saved_changes, while
Labelable::Persistence keeps transaction snapshots on individual instances.
Changing the selected instance can drop change information or leave local
snapshot state behind. Neither setting aggregates changes across all saves.
Audit multi-instance transactions and test event delivery and rollback
before changing this compatibility override.

No application model-level before_commit declaration was found in the
initial CE source search. Dependencies can still register such callbacks.
The isolated regression spec checks the framework's before/after selection
using two instances of a test-only model over an existing test table,
without adding a migration.

## Stage 4e: Rails 7.1 explicit column serializers

Set `active_record.default_column_serializer = nil` to require an explicit
coder for new calls to `serialize`. The CE model declarations found in the
source audit already specify YAML for InstallationConfig.serialized_value
and User.otp_backup_codes; Audited 5.8.0 also specifies its own coder for
Rails 7.1 and later. Preserve these declarations and the existing YAML
permitted classes. No data migration, format conversion, encryption
digest change or key rotation is introduced.

Test rejection of an implicit coder and a nested InstallationConfig
round trip. Run MFA and encrypted-credential specs with test-only keys;
the existing preflight can check installed configuration data separately.
The full suite remains necessary to catch implicit serializers in
dependencies or other application code not found by the initial search.

## Stage 4f: Rails 7.1 cache expiration and SQLite validation

Enable `active_support.raise_on_invalid_cache_expiration_time` so negative
per-call cache lifetimes raise ArgumentError instead of silently discarding
the expiration option. Valid positive TTLs and zero remain accepted. The
initial source review found positive fixed TTLs in IMAP failure tracking,
Shopify subscription snapshots and the Super Admin dashboard. Rack::Attack
uses a separate RedisCacheStore; exercise its rate-limiting tests as well.
Do not change cache format, Redis pool configuration or Redis keys.

Enable `active_record.sqlite3_adapter_strict_strings_by_default`, which
disables SQLite's double-quoted string literal compatibility mode when that
adapter is loaded. All configured environments use PostgreSQL and the
Gemfile does not include sqlite3; no SQLite runtime validation is intended.

An isolated MemoryStore regression spec checks invalid lifetimes and
normal expiration behavior without accessing or clearing Redis.

## Stage 5a: Rails 7.1 cache format

Set `active_support.cache_format_version = 7.1`. The Rails bootstrap
applies this before initializing the application cache. The new cache
coder stores expiration and version metadata separately from the value,
and avoids Marshal for supported string encodings. Non-string objects
still use Marshal by default.

The cache coder and fallback serializer in both Rails 7.2.3.1 and
8.1.4.1 recognize the 7.0 and 7.1 formats. Specs construct two stores
with different write formats over the same isolated MockRedis instance
and check both read directions, compressed values, version mismatches
and the Rack::Attack raw counter path. This exercises the installed
Rails 8.1 readers and writers, not a separately booted Rails 7.2
application. A mixed-version deployment still needs a rehearsal if
cached values contain application classes whose representation changed.

Rack::Attack 6.7.0 uses raw Redis values for its counters through its
RedisCacheStore proxy. Retain its existing pool, namespace and expiry
policy. Do not flush Redis: the same service may hold Sidekiq jobs,
authentication state, counters and other application data. No Redis
key migration or change to Active Record encryption, message metadata,
cookie serialization or model marshalling is included in this stage.

## Stage 5b: Rails 7.1 Active Record marshalling

Set `active_record.marshalling_format_version = 7.1`. The previous
default (6.1) relies on Ruby Marshal's default object representation.
The 7.1 representation stores database-form attributes, new-record
state and cached associations with loaded or present targets.
The ActiveRecord::Marshalling implementation is identical in the
reviewed Rails 7.2.3.1 and 8.1.4.1 tags; the reader is available
regardless of the selected writer format.

No direct application Marshal.dump/Marshal.load call was found in the
initial source search. Known Rails.cache consumers store counts and
hashes; Active Job record arguments normally use GlobalID rather than
Marshal. Do not change Sidekiq job serialization, database column coders
or Redis secure storage in this stage.

The isolated spec creates trusted in-memory Marshal payloads from
AccountUser records, verifies both format directions, including a
loaded account association, and restores the global writer setting
after each example. This tests two writer configurations in Rails
8.1, not a separately booted Rails 7.2 reader. Existing serialized
application objects may still have incompatible class internals.
No persisted cache entries or job payloads are rewritten.

## Stage 5c: Rails 7.1 message serializer

Set `active_support.message_serializer = :json_allow_marshal` while
explicitly retaining the legacy metadata envelope. The default
MessageVerifier and MessageEncryptor codecs now write JSON and accept
authenticated legacy Marshal payloads. Rails 7.2.3.1's symbol-based
`:marshal` serializer also recognizes JSON. Do not use the raw Marshal
module as the rollback reader: it does not implement this fallback.

JSON does not preserve every Ruby type (for example symbol keys become
strings), so compatibility of arbitrary application objects is not
implied. Known Redis::SecureStorage payloads are JSON strings before
encryption; retain its existing key derivation, cipher and TTL. Signed
GlobalID 1.2.1 signs URI strings with purpose and expiry. Cookies use
their own explicit serializer; leave cookie settings, secret_key_base,
signed-ID key derivation, Active Record encryption and job formats alone.

Regression tests exercise the actual default verifier and encryptor
with explicit legacy-format peers, purpose/expiry enforcement,
tampering rejection and Signed GlobalID lookup in both directions.
The tests run inside Rails 8.1 with trusted synthetic payloads and do
not prove an end-to-end downgrade to Rails 7.2. Rehearse existing
sessions, OAuth states and Active Storage URLs in a mixed-version
environment before production rollout. Keep Marshal read compatibility
until outstanding legacy tokens are retired; the new writer alone
does not remove Marshal deserialization.

## Stage 5d: Rails 7.1 message metadata

Enable `active_support.use_message_serializer_for_metadata` alongside
the already validated JSON writer. For supported serializers, the new
envelope stores the data directly with purpose and expiry, instead of
embedding a separately serialized Base64 string. Both formats are
recognized by the reader irrespective of the writer setting.
The metadata implementation is identical in Rails 7.2.3.1 and 8.1.4.1.

Cookies use their own NullSerializer for the inner cryptographic codec,
which is not in Metadata::ENVELOPE_SERIALIZERS; their envelope and
cookie-specific serialization remain unchanged. Redis::SecureStorage
does not supply purpose/expiry metadata to its encryptor, so this
setting does not alter its payload. Keep keys and cipher unchanged.

Extend the existing verifier/encryptor specs with forced legacy
metadata writers, direct JSON envelope assertions, signed GlobalID
and actual Active Storage verifier compatibility, expiry and purpose
rejection. The legacy writer option does not disable the new reader.
These are Rails 8.1 in-process checks, not a cross-version production
rehearsal. Existing issued URLs and sessions still need deployment
smoke checks. Do not rotate secrets or clear Redis.

## Stage 5e: Active Record encryption compatibility decision

Explicitly retain `encryption.hash_digest_class = OpenSSL::Digest::SHA1`
and `encryption.support_sha1_for_non_deterministic_encryption = true`.
These preserve the Rails 7.0 encryption configuration even when
load_defaults is advanced. The digest controls PBKDF2 key derivation,
not the AES-256-GCM data cipher. Changing it with the same environment
secrets produces different encryption keys.

The native SHA-1 fallback registers a previous non-deterministic
scheme using the primary key. It does not cover deterministic attributes.
The CE source search found User.otp_secret, Channel::Telegram.bot_token
and Integrations::Hook.access_token declared deterministic. Their
ciphertext equality and lookup/uniqueness semantics must be preserved.
The existing plaintext compatibility setting can also return unreadable
ciphertext as if it were plaintext, so successful attribute access
alone is not proof of correct decryption.

Tests use explicit SHA-1 and SHA-256 providers with test-only credentials
to establish key incompatibility and exercise real encrypted columns,
including deterministic Telegram lookup. No new ciphertext format is
enabled, no existing data is rewritten, and no key rotation is required
for this checkpoint. Do not replace the secrets of an existing database
with newly generated test keys.

To adopt SHA-256 later, separately inventory actual encrypted data,
including conditionally encrypted models; verify ciphertext by strict
authenticated decryption rather than plaintext fallback; prepare a
deterministic previous scheme and query/uniqueness tests; rehearse
migration and rollback on a database copy with its existing keys.
Non-deterministic SHA-256 writers would require a SHA-256-capable
rollback reader. Deterministic fixed schemes write with the oldest
configured scheme by default, so changing the digest alone is not a
complete deterministic migration. Retain SHA-1 compatibility until all
legacy ciphertext is accounted for. This is a deliberate compatibility
override, not an assertion that SHA-256 migration has been completed.

## Stage 6: consolidate Rails 7.1 defaults

Advance `config.load_defaults` from 7.0 to 7.1 and remove the
redundant per-setting declarations from stages 1–5. Compare the
complete 7.1 branch of Rails 8.1.4.1's load_defaults implementation
against the staged configuration before consolidation. No additional
behavior change is intended. The framework itself now sets the HTML
sanitizers, headers, loading, logging, serialization and cache defaults.

Retain these four explicit compatibility overrides:

- `active_record.belongs_to_required_validates_foreign_key = true`
- `active_record.run_commit_callbacks_on_first_saved_instances_in_transaction = true`
- `active_record.encryption.hash_digest_class = OpenSSL::Digest::SHA1`
- `active_record.encryption.support_sha1_for_non_deterministic_encryption = true`

Preserve all application-specific configuration and the behavioral
fixes introduced during the staged migration. Update the read-only
preflight's default expected configuration version to 7.1. The historical
stages above describe the original 7.0-based migration, not a second set
of defaults to apply. Validate the consolidated configuration with the
existing regression specs, eager loading, lint, preflight and full CI.
Do not enable any 7.2 defaults in this consolidation.

## Subsequent stages

| Group | Settings / behavior | Acceptance criteria |
| --- | --- | --- |
| 7.1 record behavior | Association integrity audit, commit/rollback instance audit | Model/request/job regressions; audit persisted serialized columns |
| Encryption follow-up | SHA-256 key derivation migration and legacy SHA-1 retirement | Strict decryption, deterministic lookups/uniqueness, rehearsed migration and rollback with existing keys |
| 7.2 | PostgreSQL dates, migration timestamp validation, WebP handling, YJIT | Fresh DB and existing DB, reporting, image variants, runtime resource usage |
| 8.0 | Strict freshness, regexp timeout | Conditional HTTP requests; representative regex workloads |
| 8.1 | JSON escaping, relative redirects, finder ordering, render tracking, hidden field autocomplete, environment-specific YJIT | API and browser regression tests; production-like boot |

These groups are not yet enabled by this document. Audit each setting against
existing overrides before applying it. Retain the existing job adapter and
check transaction timing separately; Rails 8.1 no longer provides the old
application-level enqueue-after-commit setting.

## Baseline and deployment constraints

Run the existing read-only preflight with
`EXPECTED_RAILS_VERSION=8.1.4.1 EXPECTED_CONFIG_DEFAULTS=7.1 bundle exec rails runner script/rails_upgrade/preflight.rb`
against an appropriate isolated database or replica. Use the installation's
existing encryption keys for persisted-data checks; temporary keys are for
fresh test fixtures only. Verify configured storage services separately.

Do not change persisted formats merely to remove compatibility settings.
Inventory data and validate mixed-version readers before changing writers;
rollback may require retaining the old write format or restoring data.
Keep the main version checkpoint independently deployable. Advance
`config.load_defaults` only after the corresponding settings have been
reviewed and validated. The local CE smoke test and CI do not establish
compatibility with every existing production database or external integration.
