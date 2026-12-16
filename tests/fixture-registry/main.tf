# Needs the network: exact-pinned public sources that cannot be built locally.

module "registry_a" {
  source  = "cloudposse/label/null"
  version = "0.25.0"
}

# OpenTofu fetches a registry package once and copies it without .git for the
# second caller; both must still report the same commit.
module "registry_b" {
  source  = "cloudposse/label/null"
  version = "0.25.0"
}

# A subdirectory of the same package and version shares its commit too.
module "registry_subdir" {
  source  = "cloudposse/label/null//exports"
  version = "0.25.0"
}

# An archive over https: not git, even though the URL contains "github".
module "archive" {
  source = "https://codeload.github.com/cloudposse/terraform-null-label/tar.gz/refs/tags/0.25.0//terraform-null-label-0.25.0?archive=tar.gz"
}

# The same archive with no //subdir in its address.
module "archive_flat" {
  source = "https://codeload.github.com/cloudposse/terraform-null-label/tar.gz/refs/tags/0.25.0?archive=tar.gz"
}

module "manifest" {
  source = "../.."
}
