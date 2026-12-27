# Release status

## v1.4.6 — Stale revision handling

Stale edits and profile updates return a validation error so the caller can refresh before trying again. Apply the [revision migration](../supabase/migrations/202612260001_nonretryable_revision_conflicts.sql) after earlier migrations. This release uses iOS 1.0/build 27.

## v1.4.5 — Direct access and Keychain guidance

[Agent instructions](../AGENTS.md) explain how to check available Supabase access and reuse a credential in memory for one task. This documentation release uses iOS 1.0/build 26. App behaviour and backend logic are unchanged.

## v1.4.4 — Measurement and Growth guidance

[Agent instructions](../AGENTS.md) now cover direct access, safe measurement imports, Growth tab selection and matching percentile colours. This documentation release uses iOS 1.0/build 25. App behaviour and backend logic are unchanged.

## v1.4.3 — Extraction evaluation guidance

Use the [testing guide](TESTING.md#extraction-model-comparisons) to compare model responses with validated outcomes. This documentation release uses iOS 1.0/build 24. Extraction settings and app behaviour are unchanged.

## v1.4.2 — Luna extraction

Both Edge Functions default to GPT-6 Luna with low reasoning. Explicit model overrides still take precedence. The existing recording safeguards and confirmation flow remain in place. The iOS version is 1.0/build 23.

## v1.4.1 — Growth navigation and chart colours

Switching between Weight and Length / height stays on Growth. The weight chart uses the same percentile line colours as the length/height chart. This version uses iOS 1.0/build 22.

## v1.4.0 — length and height

In Growth, switch to Length / height to record measurements in centimetres with a date and measurement position. When the baby has a confirmed WHO growth profile, see the length/height-for-age curves and the corresponding percentiles. The original measurements stay visible alongside the chart. The release candidate uses iOS 1.0/build 21.

## v1.3.3 — latest diaper change

“When was she last changed?” asks for the time of the most recent recorded diaper change, including wet, dirty and mixed diapers. With multiple baby profiles, ask using the baby’s profile name. The release uses iOS 1.0/build 20.

## v1.3.2 — corrected feeding export

The public runtime and regression fixtures include the immediate-feeding timestamp fix described below. Examples use synthetic observations. The source passes backend type checks and 197 mocked tests, Python/security, isolated PostgreSQL, 61 Swift core and 73 native simulator tests, an unsigned Release build, deterministic project generation, Siri-resource checks and bundle scanning. Numerical WHO tables are validated from local downloads and excluded from publication. No new physical speech or paid-model accuracy is claimed.

## v1.3.1 — immediate feeding timestamps

A complete feeding statement with “just drank” or “just now” can use the phone’s captured request time when extraction leaves the time incomplete. The change preserves the spoken amount and baby selection. Synthetic handler tests check the persistence payload and conflicting times.

The update is prepared for iOS 1.0/build 19. Automated fixtures do not establish on-device speech recognition.

## v1.3.0 — pronoun recordings

Adds separate optional voice pronouns, deterministic recording targets and peed/pooped wording. Existing profiles stay unspecified. Multi-baby questions/corrections still use profile names. Automated fixtures do not establish physical recognition or paid-model accuracy. This describes source behavior; deployment and installation use each operator’s own backend and signing configuration.

## v1.2.1 — iOS 1.0 (17)

This documentation-only patch corrects stale release/version claims and clarifies historical Siri acceptance. App and backend source are unchanged from v1.2.0, which improved recent-event recording, memory browsing and recorded sleep-state replies. It retains conversational recorded-care queries across feeding, diapers, sleep, weight and milestones. Configure your own backend, Auth and development signing through [README](../README.md). No hosted service access, family accounts, signing credentials or App Store/TestFlight binary is included.

The public snapshot has independent Git history. Examples and fixtures are synthetic, not records of a real child. WHO numerical CSVs are excluded and downloaded locally under the separate [third-party terms](../THIRD_PARTY_NOTICES.md). The MIT license covers original application code, documentation and artwork; it does not relicense third-party material or imply endorsement. The public snapshot is not byte-identical to the developer-installed application.

## Changes in v1.2.0

“Had” with one explicit mL quantity now validates as feeding. “Just now” accepts a zero-minute relative interpretation at the captured request reference; conflicting clocks or earlier dates still clarify. Questions, negations, plans, ambiguous amounts and unnamed multiple-child requests cannot create events.

Memory forms use “Record a memory” and “Memory” without a first-time option. Search titles/notes, sort newest first, oldest first or A–Z, and preserve month-only precision. Care/status reports exclude memories; explicit memory questions remain supported. Sleep-state replies identify the last recorded transition and missing next event, with an out-of-date warning after six hours.

## Query behavior

Compositional interpretation distinguishes recorded sleep state from historical sleep, existence from counts, latest records from latest subtypes, durations from elapsed time, and consumed milk from unsupported offered/remaining observations. Missing records do not prove that an activity did not occur. Open sleep is shown separately from completed duration; stale or inconsistent histories produce qualified answers. Short feeding follow-ups may bind an exact prior record, with explicit names/times taking precedence. [Taxonomy, examples and limitations](CONVERSATIONAL_QUERIES.md)

## Verification

The v1.2.0 sanitized source passed 145 current-care and 42 legacy backend tests/type checks, 60 Swift core tests, 72 native simulator tests, six Python security tests, isolated PostgreSQL, unsigned iPhone-SDK compilation, source/bundle secret scans and compiled English/Cantonese Siri-resource checks. Validation-only WHO CSVs matched the pinned manifest and remain excluded from publication.

For v1.2.1, application/backend/test/configuration bytes and modes are unchanged; those source-bound results remain applicable. Documentation, local links, release mappings, the exact exported tree and secret/privacy boundaries are rechecked. This source-only metadata patch does not install a new binary or establish new live model/speech accuracy. Historical results remain separate; older source tags were sanitized only to replace sample observation values, and their rewritten trees were revalidated. Counts from different releases are not combined. Run [testing](TESTING.md) to reproduce checks with synthetic mocks or disposable PostgreSQL.

Historical bounded physical checks are documented in [acceptance coverage](ACCEPTANCE.md). They do not prove every new paraphrase, historical window, follow-up or Cantonese response. Do not restart stopped physical/paid suites without explicit authorization.

## Runtime limits

Siri uses a short trigger followed by a prompted description. Unrestricted trailing speech inside one App Shortcut utterance is not promised. Recording requires internet access; uncertain submissions retry the original prepared request rather than creating a general offline queue. The app UI is English; Cantonese recognition depends on the phone's configured Siri language.

With multiple babies, simple recordings accept one unique configured she/he pronoun when all active profiles have settings; ambiguous or complex descriptions need a name. Questions/corrections require an explicit profile name. Selection or follow-up context cannot replace a voice target. Batches validate/save atomically, and edits/deletions need separate confirmation. Context is in-memory and expires after ten minutes. Naps are defined by local start time because no nap label is stored. Offered/remaining/estimated milk observations and broad semantic milestone matching are not stored or inferred. Incomplete snapshots fail explicitly above 10,000 records per domain. Growth charts make no medical conclusions.

## Backend upgrades

Apply all seven migrations in filename order before deploying the matching functions. `202611190001_voice_pronouns.sql` adds the optional profile pronoun and compatible save RPC; `202611160001_read_snapshot.sql` adds a stable security-invoker snapshot under caller RLS. Preserve all previously applied migration bytes and legacy RPC contracts. Keep gateway JWT verification enabled and the `private` schema unexposed. Run the read-only post-migration checks; never run destructive SQL fixtures on a hosted database. [API](CARE_API.md), [security](SECURITY_AUDIT.md)
