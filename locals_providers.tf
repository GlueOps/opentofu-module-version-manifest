# Provider facts, read at plan time from .terraform.lock.hcl: the version
# selected at init and the declared constraint.

locals {
  lock_path = "${path.root}/.terraform.lock.hcl"
  lock_raw  = try(fileexists(local.lock_path), false) ? file(local.lock_path) : ""

  # Stage 1: capture each `provider "<addr>" { ... }` block whole.
  # Non-greedy body up to the first line-initial `}` closes on the block, not on
  # the `]` that ends the hashes list.
  lock_blocks = regexall("(?s)provider\\s+\"([^\"]+)\"\\s*\\{(.*?)\\n\\}", local.lock_raw)

  # Stage 2: pull fields out of each body independently, so field order in the
  # lock file does not matter and a missing `constraints` is not fatal.
  providers_out = {
    for b in local.lock_blocks : b[0] => {
      version     = try(regex("version\\s*=\\s*\"([^\"]+)\"", b[1])[0], "unknown")
      constraints = try(regex("constraints\\s*=\\s*\"([^\"]+)\"", b[1])[0], "n/a")
    }
  }
}
