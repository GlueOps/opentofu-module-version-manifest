# Run with TF_DATA_DIR set, as the dflook GitHub Actions do. The module is
# sourced from git so that it is installed under the data directory.

module "manifest" {
  source = "git::file:///fx/manifest.git?ref=test"
}

module "tag" {
  source = "git::file:///fx/mod.git?ref=v1.0.0"
}

module "subdir" {
  source = "git::file:///fx/mod.git//sub?ref=v1.0.0"
}

module "local" {
  source = "./modules/local"
}
