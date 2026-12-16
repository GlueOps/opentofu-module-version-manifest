# Sources point at the repository tests/setup-fixtures.sh builds, so the test
# needs no network beyond the provider download and every commit is known.

terraform {
  required_providers {
    null = { source = "hashicorp/null", version = "3.2.4" }
  }
}

module "manifest" {
  source = "../.."
}

module "tag" {
  source = "git::file:///fx/mod.git?ref=v1.0.0"
}

module "annotated_tag" {
  source = "git::file:///fx/mod.git?ref=v2.0.0"
}

module "branch" {
  source = "git::file:///fx/mod.git?ref=main"
}

module "default_branch" {
  source = "git::file:///fx/mod.git"
}

# Same repository and ref as "tag": OpenTofu fetches the package once and copies
# it without .git for the second caller.
module "subdir" {
  source = "git::file:///fx/mod.git//sub?ref=v1.0.0"
}

module "local" {
  source = "./modules/local"
}
