run "git_sources" {
  command = plan

  assert {
    condition = alltrue([
      for k in ["tag", "annotated_tag", "branch", "default_branch", "subdir"] :
      module.manifest.manifest.modules[k].source_type == "git"
    ])
    error_message = "every git:: source must be classified as git"
  }

  assert {
    condition     = module.manifest.manifest.modules["tag"].resolved_commit == jsondecode(file("/fx/expected.json")).v1
    error_message = "tag: wrong resolved_commit"
  }

  assert {
    condition     = module.manifest.manifest.modules["tag"].ref_type == "tag"
    error_message = "tag: wrong ref_type"
  }

  assert {
    condition     = module.manifest.manifest.modules["annotated_tag"].resolved_commit == jsondecode(file("/fx/expected.json")).v2
    error_message = "annotated tag must resolve to the commit, not the tag object"
  }

  assert {
    condition     = module.manifest.manifest.modules["branch"].resolved_commit == jsondecode(file("/fx/expected.json")).main
    error_message = "branch: wrong resolved_commit"
  }

  assert {
    condition     = module.manifest.manifest.modules["branch"].ref_type == "branch"
    error_message = "branch: wrong ref_type"
  }

  assert {
    condition     = module.manifest.manifest.modules["default_branch"].resolved_commit == jsondecode(file("/fx/expected.json")).main
    error_message = "default branch: wrong resolved_commit"
  }

  assert {
    condition     = module.manifest.manifest.modules["default_branch"].ref_type == "default_branch"
    error_message = "default branch: wrong ref_type"
  }

  assert {
    condition     = module.manifest.manifest.modules["subdir"].resolved_commit == jsondecode(file("/fx/expected.json")).v1
    error_message = "subdir: wrong resolved_commit"
  }

  assert {
    condition     = module.manifest.manifest.modules["subdir"].subdir == "sub"
    error_message = "subdir: wrong subdir"
  }
}

run "local_source" {
  command = plan

  assert {
    condition     = module.manifest.manifest.modules["local"].source_type == "local"
    error_message = "local: wrong source_type"
  }

  assert {
    condition     = module.manifest.manifest.modules["local"].resolved_commit == "n/a"
    error_message = "local: a local module has no commit"
  }

  assert {
    condition     = module.manifest.manifest.modules["local"].content_hash != "n/a"
    error_message = "local: content_hash missing"
  }
}

run "providers" {
  command = plan

  assert {
    condition     = module.manifest.manifest.providers["registry.opentofu.org/hashicorp/null"].version == "3.2.4"
    error_message = "provider version must come from the lock file"
  }

  assert {
    condition     = module.manifest.manifest.providers["registry.opentofu.org/hashicorp/null"].constraints == "3.2.4"
    error_message = "provider constraints must come from the lock file"
  }
}
