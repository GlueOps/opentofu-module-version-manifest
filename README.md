<!-- BEGIN_TF_DOCS -->
# opentofu-module-version-manifest

Records which provider versions, module versions and module git commits a root
configuration resolved, in that configuration's own state file. The record is
computed at plan and stored by the apply.

## Usage

One block, once per root configuration. No variables and **no provider
dependencies**: it uses only built-in functions and the built-in `terraform_data`
resource, so it adds nothing to your lock file.

(The `terraform` provider listed under Providers below is OpenTofu's built-in one,
which backs `terraform_data`. It is not downloaded and never appears in your
`.terraform.lock.hcl`.)

<!-- x-release-please-start-version -->
```hcl
module "version_manifest" {
  source = "git::https://github.com/GlueOps/opentofu-module-version-manifest.git?ref=v0.1.0"
}
```
<!-- x-release-please-end -->

Then `tofu apply` as normal. Every module and provider in the configuration is
discovered automatically.

The record changes only when a resolved dependency changes: a provider version in
the lock file, or an installed module's source, version, commit or files. The plan
then shows one in-place update of `terraform_data.manifest`. Commits, branch
switches and edits to the root configuration's own files leave the plan clean.

## Limits

- **Advisory, not attestable.** It is written by the same operator, on the same
  machine, with write access to state. It detects accidental drift and proves
  nothing against intent.
- **No history and no timestamp.** Each apply overwrites the previous record. For
  ordering within one configuration use `lineage` and `serial` from the same state
  file.
- **No deployment identity** beyond `workspace`. Two root configurations with the
  same dependencies produce identical records; whoever collects them must note
  which state each came from.
- **The root configuration and its inputs are not recorded**, only its
  dependencies.
- **A `-target` apply can leave the record stale**, and a partly failed apply can
  store a record for changes that did not all happen.
- **A reused working directory can mislead.** A module call you removed stays in
  `modules.json` and so stays in the record, and a module that shares a git
  repository and branch with one fetched by a later `tofu init` can report the
  later commit. A fresh `tofu init` per run, as in CI, avoids both.
- **A saved plan must be applied from the same working directory state.** If the
  lock file or installed modules change between `tofu plan -out` and `tofu apply`,
  the apply fails with `Provider produced inconsistent final plan`. That is not a
  provider bug: plan again.
- **`TF_DATA_DIR` works when this module is fetched from git or a registry.**
  Sourced by local path with `TF_DATA_DIR` set, it cannot find the data directory
  and records no modules.
- **Without a `.terraform.lock.hcl`, `providers` is empty.**
- **Editing a local module's files changes its `content_hash`**, which shows as a
  change to the record.
- **A module source URL is recorded whole**, including any credentials embedded
  in it.
- **Reading the record needs read access to state.**
- **Commit resolution reads the git checkout OpenTofu leaves under the data
  directory.** That layout is not a supported interface; where it cannot be read
  the value is `"unknown"` rather than an error.

## Reading the record

The record is a JSON string stored in `terraform_data.manifest`.

**Select on the payload, not on the module call name.** The block's name is the
consuming configuration's choice, and it may sit inside a wrapper module. Match on
`producer`, check `schema.major`, and treat an empty result as an error:

```sh
jq '[ .resources[]
      | select(.mode=="managed" and .type=="terraform_data")
      | . as $r | .instances[]
      | (.attributes.input.value? | strings | try fromjson catch empty | objects) as $m
      | select($m.producer? == "GlueOps/opentofu-module-version-manifest")
      | { address: ($r.module // "root"), manifest: $m } ]
    | if length == 0 then error("no version-manifest record in this state") else . end' terraform.tfstate
```

Note `.attributes.input.value`: `input` is typed `any`, so state stores it as
`{"type":…,"value":…}` and the payload is double-encoded JSON.

`tofu show -json` returns `.values.input` already unwrapped. It needs an
initialised working directory, and it is the way to read an encrypted state:

```sh
tofu show -json | jq '[ .. | objects
                        | select(.type? == "terraform_data")
                        | .values.input? | strings | try fromjson catch empty | objects
                        | select(.producer? == "GlueOps/opentofu-module-version-manifest") ]
                      | if length == 0 then error("no version-manifest record in this state") else . end'
```

## The record

```json
{
  "schema":    { "major": 2, "minor": 0 },
  "producer":  "GlueOps/opentofu-module-version-manifest",
  "workspace": "default",
  "providers": {
    "registry.opentofu.org/hashicorp/random": {
      "version":     "3.9.0",
      "constraints": "~> 3.6"
    }
  },
  "modules": {
    "from_git_branch": {
      "source":           "git::https://github.com/example/mod.git?ref=main",
      "source_type":      "git",
      "declared_ref":     "main",
      "ref_type":         "branch",
      "resolved_version": "n/a",
      "resolved_commit":  "38364d79c1082de13373666252e1276975919543",
      "subdir":           "n/a",
      "content_hash":     "<sha256>"
    }
  }
}
```

`modules` is keyed by module address without the `module.` prefixes, so a nested
call appears as `parent.child`. This module lists itself.

### Schema compatibility

`schema.major` increments only on a breaking change; `schema.minor` on an additive
one. Within a given `major`:

- fields are never removed, renamed or retyped, and the meaning of a sentinel value
  never changes;
- fields **may** be added, and the value sets of `source_type` and `ref_type` **may**
  grow.

So a consumer should pin on `schema.major`, ignore fields it does not recognise, and
treat an unrecognised `source_type` or `ref_type` as opaque.

### `n/a` and `unknown`

- **`n/a`**: not applicable to this source type (a local module has no commit).
- **`unknown`**: applicable, but could not be resolved.

A module whose source could not be classified (`source_type: "other"`) reports
`unknown` rather than `n/a`: without knowing what kind of source it is, no field can
be called inapplicable.

### Fields

- `source`: the source address as OpenTofu normalised it.
- `source_type`: `registry`, `git`, `local` or `other`. Anything that is not a
  registry address, a `git::` source or a local path is `other`, including archives
  over HTTPS and OCI sources.
- `declared_ref`: the `?ref=` of a git source, or `n/a`.
- `ref_type`: `tag`, `branch`, `commit`, `default_branch`, `n/a` or `unknown`. The
  source string cannot tell a tag from a branch, so this is read from the clone's
  refs.
- `resolved_version`: the version a registry module resolved to, whatever
  constraint was declared.
- `resolved_commit`: always a commit SHA, including for annotated tags.
- `subdir`: the `//path` portion of the source, if any.
- `content_hash`: see below.

### Coverage by module source type

| Source type | `resolved_version` | `resolved_commit` | `content_hash` |
|---|---|---|---|
| Registry | ✅ | ✅ when the registry points at a git repository, else `n/a` | ✅ |
| Git, any ref or none | `n/a` | ✅ | ✅ |
| Local path | `n/a` | `n/a` | ✅ |
| Other | `unknown` | `unknown` | ✅ |

OpenTofu fetches a given package once and copies it, without `.git`, for every other
module that uses the same package. Those modules take their commit from the one that
kept the clone.

### `content_hash`

Computed for every module with a readable directory. The algorithm is fixed so that
a consumer can recompute it against an upstream checkout:

1. Collect files under the module directory matching `**/*.tf`, `**/*.tf.json`,
   `**/*.tofu`, `**/*.tofu.json`, `**/*.tftpl`, `**/*.tpl`; discard any path
   beginning `.terraform/`.
2. Sort the relative paths.
3. For each, form `"<relative path>:<sha256 of the file, lowercase hex>"`.
4. Join those strings with a single `\n`, with no trailing newline.
5. `content_hash` is the lowercase hex sha256 of that string.

A module with no matching files reports `n/a` (or `unknown` if unclassified).

## Upgrading from 0.0.x

The record is now schema major 2. The first plan after upgrading shows one in-place
update of `terraform_data.manifest`.

- `root_config` is gone, with `git_commit`, `git_branch`, `git_dirty`, `files` and
  `fingerprint`. Take the commit from the pipeline run that applied.
- `providers.*.installed_binary_versions` is gone. `version` is what the lock file
  selected.
- `modules.*.dir` is gone.
- Only a `git::` source is `source_type: "git"`. An archive URL that merely contains
  `.git`, such as one on `codeload.github.com`, is now `other`, and its fields report
  `unknown` where they reported `n/a`.
- Every call to the same registry module version now reports the same
  `resolved_commit`; before, all but one reported `n/a`.
- A `jq` filter reading a removed field gets `null`, not an error, so check
  `schema.major`.

## Why

Git records what was declared. Nothing OpenTofu writes records what was resolved at
the last apply:

| Artifact | Providers | Modules |
|---|---|---|
| State file | source address only | module path only |
| `.terraform.lock.hcl` | version, constraints, hashes | nothing |
| `modules.json` in the data directory | nothing | version for registry modules; git sources keep the raw `?ref=` |

The lock file and the data directory describe the working directory now, not the
last apply. Run `tofu init -upgrade` after an apply and they describe a configuration
that was never applied. This module copies the resolved values into state.

## Development

Everything runs in Docker, in the same images CI uses:

```sh
./scripts/test.sh   # fmt, validate and the fixture tests, on the oldest supported and the current OpenTofu
./scripts/docs.sh   # regenerate README.md from docs/.header.md
```

`README.md` is generated: edit `docs/.header.md` and run `./scripts/docs.sh`.

[`examples/complete`](examples/complete) shows every module source shape in one
configuration:

```sh
cd examples/complete && tofu init && tofu apply
```

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.6.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_terraform"></a> [terraform](#provider\_terraform) | n/a |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [terraform_data.manifest](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |

## Inputs

No inputs.

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_manifest"></a> [manifest](#output\_manifest) | The version manifest as an object, for use elsewhere in the configuration. |
| <a name="output_manifest_json"></a> [manifest\_json](#output\_manifest\_json) | The version manifest as a JSON string, identical to what is stored in state. |
<!-- END_TF_DOCS -->
