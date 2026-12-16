# Changelog

## [0.1.0](https://github.com/GlueOps/opentofu-module-version-manifest/compare/v0.0.2...v0.1.0) (2026-12-16)


### ⚠ BREAKING CHANGES

* schema.major is 2. `root_config`, `providers.*.installed_binary_versions` and `modules.*.dir` are removed. The first plan after upgrading shows one in-place update of `terraform_data.manifest`.

### Features

* record resolved dependencies only (schema 2) ([#12](https://github.com/GlueOps/opentofu-module-version-manifest/issues/12)) ([c0c3fb9](https://github.com/GlueOps/opentofu-module-version-manifest/commit/c0c3fb976915cab127848740e5c1c9b91d07befe))

## [0.0.2](https://github.com/GlueOps/opentofu-module-version-manifest/compare/v0.0.1...v0.0.2) (2026-09-03)


### Continuous Integration

* have release-please keep the README usage example on the latest tag ([#3](https://github.com/GlueOps/opentofu-module-version-manifest/issues/3)) ([975e2e7](https://github.com/GlueOps/opentofu-module-version-manifest/commit/975e2e745a8ae269b427f80c8f33cc255037a210))

## 0.0.1 (2026-09-03)


### Features

* record resolved provider and module versions into state at apply time ([#1](https://github.com/GlueOps/opentofu-module-version-manifest/issues/1)) ([252c458](https://github.com/GlueOps/opentofu-module-version-manifest/commit/252c458f206b924e31c79872ab4552b97d2cc6fa))
