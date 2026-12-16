<!-- BEGIN_TF_DOCS -->
# opentofu-module-version-manifest

Records **what was actually resolved and applied** — provider versions, module
versions, and git commit SHAs — into your OpenTofu state file, at apply time.

## Why

Git records what was *declared*. Nothing OpenTofu writes natively records what was
*resolved*:

| Artifact | Providers | Modules | Semantics |
|---|---|---|---|
| State file | source address only, **no version** | module path only | written by last apply |
| `.terraform.lock.hcl` | version + constraints + hashes | **nothing** | resolved at init |
| `.terraform/modules/modules.json` | — | `Version` for registry only; git sources keep the raw `?ref=` string | resolved at init |
| `tofu show -json` | `provider_name`, `version_constraint` | `source`, `version_constraint` | declared |
| `tofu version -json` | `provider_selections` | — | resolved, *at command time* |

The lock file documentation is explicit: *"the dependency lock file tracks only
provider dependencies. OpenTofu does not remember version selections for remote
modules."* And `modules.json` never records a commit SHA for git sources.

So all version truth lives in `.terraform/` and `.terraform.lock.hcl`, which describe
**the working directory now** — not **the moment of the last apply**. Run
`tofu init -upgrade` after an apply and those files describe a configuration that was
never applied, with nothing to flag the discrepancy.

This module reads those files *during the apply* and bakes the resolved values into
state, where they survive.

## Usage

One block, once per root configuration. No variables, no wiring, no wrapper script,
and **no provider dependencies** — it uses only built-in functions and the built-in
`terraform_data` resource, so it adds nothing to your lock file.

(The `terraform` provider listed under Providers below is OpenTofu's built-in one,
which backs `terraform_data`. It is not downloaded and never appears in your
`.terraform.lock.hcl`.)

<!-- x-release-please-start-version -->
```hcl
module "version_manifest" {
  source = "git::https://github.com/GlueOps/opentofu-module-version-manifest.git?ref=v0.0.2"
}
```
<!-- x-release-please-end -->

Then `tofu apply` as normal. Every module and provider in the configuration is
discovered automatically.

## Reading the record

The record is a JSON string stored in `terraform_data.manifest`.

**Select on the payload, not on the module call name.** The name of the block is the
consuming configuration's choice, and it may sit inside a wrapper module or use
`for_each`. A selector that hard-codes a name returns nothing — and `jq` exits 0 — so
a whole deployment silently reports as having no data. Match on `producer` instead,
and treat a zero-row result as an error:

```sh
jq '[ .resources[]
      | select(.mode=="managed" and .type=="terraform_data")
      | . as $r | .instances[]
      | (.attributes.input.value | fromjson) as $m
      | select($m.producer? == "GlueOps/opentofu-module-version-manifest")
      | { address: ($r.module // "root"), manifest: $m } ]' terraform.tfstate
```

Note `.attributes.input.value`: `input` is typed `any`, so state stores it as
`{"type":…,"value":…}` — the payload is double-encoded JSON.

`tofu show -json` also works and returns `.values.input` already unwrapped, but it
requires an initialised working directory (`.terraform/` present) and so cannot read
a state file on its own:

```sh
tofu show -json | jq '[ .. | objects
                        | select(.type? == "terraform_data")
                        | .values.input? // empty | fromjson
                        | select(.producer? == "GlueOps/opentofu-module-version-manifest") ]'
```

Recursive descent (`..`) rather than `.values.root_module.child_modules[]`, because
that path is one level deep and misses a nested module call.

## Output

```json
{
  "schema":    { "major": 1, "minor": 0 },
  "producer":  "GlueOps/opentofu-module-version-manifest",
  "workspace": "default",
  "root_config": {
    "files":       { "main.tf": "<sha256>" },
    "fingerprint": "<sha256 over the sorted per-file hashes>",
    "git_commit":  "<40-hex sha>",
    "git_branch":  "main",
    "git_dirty":   "unknown"
  },
  "providers": {
    "registry.opentofu.org/hashicorp/random": {
      "version":                   "3.9.0",
      "constraints":               "~> 3.6",
      "installed_binary_versions": ["3.9.0"]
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
      "content_hash":     "<sha256>",
      "dir":              ".terraform/modules/from_git_branch"
    }
  }
}
```

`version` is what the lock file selected; `installed_binary_versions` lists the
versions whose binaries are actually on disk under `.terraform/providers/`. It is
**always a list**, normally of one element — a stale version directory can survive
`init -upgrade`, and emitting that as a joined string would break a consumer casting
the field to a version type.

### Schema compatibility

`schema.major` increments only on a breaking change; `schema.minor` on an additive
one. Within a given `major`, this module guarantees:

- fields are never removed, renamed, or retyped, and the meaning of a sentinel value
  never changes;
- fields **may** be added, and the value sets of `source_type` and `ref_type` **may**
  grow.

So a consumer should pin on `schema.major`, ignore fields it does not recognise, and
treat an unrecognised `source_type` or `ref_type` as opaque rather than assuming it is
one of the values below.

### Deployment identity and time

`workspace` is the only deployment identifier available to configuration; without it
two workspaces of one root module produce byte-identical records.

There is **no timestamp**, and no way to add one honestly. `plantimestamp()` changes
on every plan, so putting it in the payload would make the resource show a diff on
every `tofu plan` — and `terraform_data.input` updates in place regardless of
`triggers_replace`, so it cannot be gated to recompute only on change. A state file
carries no apply time either.

For ordering **within one configuration**, use `lineage` + `serial` from the top level
of the same state file. **Cross-configuration time ordering is not possible from state
alone** — there is no field that would support it and none is coming. A consumer that
needs it must record ingestion time out of band, from whatever the backend provides
(file mtime, or an object store's `LastModified`/version id). This is stated plainly so
that nobody designs a table around a timestamp column that will never be populated.

### `n/a` vs `unknown`

Strictly distinguished, never silently omitted:

- **`n/a`** — not applicable to this source type (a registry module has no commit)
- **`unknown`** — applicable, but could not be resolved

A module whose source could not be classified (`source_type: "other"`) reports
**`unknown`** for every derived field, never `n/a`: if we do not know what kind of
source it is, we cannot claim a field is inapplicable to it. This matters for coverage
metrics — counting unclassified sources as legitimately versionless hides blind spots
exactly where they are most likely.

### Value sets

Closed for a given `schema.major`, but they may grow — treat unrecognised values as
opaque rather than erroring:

- `source_type`: `registry`, `git`, `local`, `other`
- `ref_type`: `tag`, `branch`, `commit`, `default_branch`, `n/a`, `unknown`

### `subdir`

The `//path` portion of a git source, or `n/a`. Kept as its own field rather than as a
`source_type` value: "is this git?" and "does it point at a subdirectory?" are
orthogonal, and a fifth `source_type` would silently stop matching a consumer's
existing `source_type = 'git'` filter — an under-count with no error.

### Coverage by module source type

| Source type | `resolved_version` | `resolved_commit` | `content_hash` |
|---|---|---|---|
| Registry | ✅ | ✅ *when served as a clone* | ✅ |
| Git tag (`?ref=v1.2.3`) | `n/a` | ✅ | ✅ |
| Git branch (`?ref=main`) | `n/a` | ✅ | ✅ |
| Git commit (`?ref=<sha>`) | `n/a` | ✅ | ✅ |
| Git, no ref (default branch) | `n/a` | ✅ | ✅ |
| Git subdirectory (`//sub`) | `n/a` | ✅ *usually* — see below | ✅ |
| Local path (incl. absolute) | `n/a` | `n/a` | ✅ |
| Unclassified (`other`) | `unknown` | `unknown` | `unknown` |

**Registry modules may carry a commit too.** The registry serves some modules as a real
git clone and others as an archive. Where a clone is present its commit is recorded
alongside the version; where it is not, `resolved_commit` is `n/a`, because a registry
module's authoritative identity is its version and an archive genuinely has no commit
on disk.

**The one case that can genuinely fail.** For `git::<url>//subdir`, the clone lives at
the checkout root while `modules.json` points `Dir` at the subdirectory; both are
searched, so the SHA resolves normally. But go-getter fetches a given repo+ref **once**
and copies it — without `.git` — for any later caller of the same package. A `//subdir`
module can therefore end up with no git metadata at all. Where a sibling module uses the
same repo and ref, its SHA is authoritative for both and is used. Where none does,
`resolved_commit` is `"unknown"` and `content_hash` is the only identity available.

`ref_type` reports whether the declared ref was a `tag`, `branch`, `commit`, or the
remote's `default_branch` — the source string alone cannot distinguish these, so it is
derived from the clone's refs, read both loose (`.git/refs/…`) and packed. Reading only
`packed-refs` would make the answer depend on whether the repository happened to have
been garbage-collected. The commit-shaped heuristic is applied last, so a branch or tag
legitimately named like a short hex string is still classified correctly.

### `content_hash`, normatively

Computed for **every** module with a readable directory, not only local ones — it is
the only identity a deduplicated subdirectory module has. The algorithm is specified
here so that a consumer can recompute it independently against an upstream checkout and
map a hash back to a tag:

1. Collect files under the module directory matching `**/*.tf`, `**/*.tf.json`,
   `**/*.tftpl`, `**/*.tpl`; discard any path beginning `.terraform/`.
2. Sort the resulting relative paths (lexicographic, as `sort()` orders them).
3. For each, form `"<relative path>:<sha256 of file contents, lowercase hex>"`.
4. Join those strings with a single `\n`, with no trailing newline.
5. `content_hash` is the lowercase hex sha256 of that joined string.

A module with no matching files reports `n/a` (or `unknown` if unclassified).

Only Terraform sources are hashed because a module's identity is its Terraform source:
a README beside it is not part of the module, and hashing every file would make the
value unstable whenever a tool writes output into the directory, since that output
feeds back into the next hash.

## Guarantees and limits

**Self-contained.** `.terraform.lock.hcl` and `.terraform/` are read only *during* the
apply. Afterwards you can delete them entirely and the record stays complete: every
value is a resolved literal.

**Survives re-initialization.** The record lives in state, so `tofu init -upgrade` can
no longer overwrite the evidence of what was applied. Until you apply again, the
manifest reports the versions the deployed infrastructure was actually built with.

**Advisory, not attestable.** It is produced by the same operator, on the same machine,
with write access to state. It detects accidental drift; it proves nothing against
intent. Do not present it to an auditor as tamper-proof evidence.

**Written at plan time of the apply.** `terraform_data` has no dependencies, so it can
be written even if the apply later fails partway — the record may then describe an
apply that only partly happened. The state `serial` bounds this.

**No history.** Each apply overwrites the previous record.

**`git_dirty` is always `"unknown"`.** Cleanliness cannot be derived from git's plumbing
files without running `git status`. Use `root_config.fingerprint` instead: it hashes the
`.tf` bytes that were actually applied, so an independent system can compare them
against the tree at `git_commit` itself.

**Root repo detection walks up to 5 directories** from `path.root` looking for
`.git/HEAD`. A `.git` *file* (worktrees, submodules) yields `"unknown"` rather than a
wrong answer.

**Git SHA reading depends on go-getter's on-disk layout,** which is not a supported
interface. OpenTofu leaves a real git clone under `.terraform/modules/`. When the source
names a `?ref=` — branch, tag or commit — that clone's `HEAD` is detached and holds the
raw SHA outright. When it names no ref, `HEAD` is instead a symref to the default
branch, so the loose-ref read is a normal path, not a fallback; `packed-refs` is then
read if the ref is packed, and the value degrades to `"unknown"` rather than failing if
none match.

## Useful to know

`resolved_commit` is always a *commit* SHA, including for annotated tags. An
annotated tag is its own git object, so `git ls-remote refs/tags/v1.0.0` reports the
tag object rather than the commit — you need `refs/tags/v1.0.0^{}` for that. Because
this module reads the checked-out `HEAD`, it records the peeled commit directly, which
is the value you actually want when comparing against a repository's history.

Plain `tofu init` does **not** re-fetch a module tracking a git branch — it stays at the
already-cloned commit. Only `tofu init -upgrade` moves it. So a branch-sourced module is
more stable across ordinary runs than it looks, but it does move silently on upgrade,
which is exactly what `resolved_commit` captures.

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
