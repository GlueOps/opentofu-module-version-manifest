run "registry" {
  command = plan

  assert {
    condition     = module.manifest.manifest.modules["registry_a"].source_type == "registry"
    error_message = "registry: wrong source_type"
  }

  assert {
    condition     = module.manifest.manifest.modules["registry_a"].resolved_version == "0.25.0"
    error_message = "registry: wrong resolved_version"
  }

  assert {
    condition     = module.manifest.manifest.modules["registry_a"].resolved_commit == "488ab91e34a24a86957e397d9f7262ec5925586a"
    error_message = "registry: wrong resolved_commit"
  }

  assert {
    condition     = module.manifest.manifest.modules["registry_b"].resolved_commit == module.manifest.manifest.modules["registry_a"].resolved_commit
    error_message = "two calls to one registry version must report the same commit"
  }

  assert {
    condition     = module.manifest.manifest.modules["registry_subdir"].resolved_commit == module.manifest.manifest.modules["registry_a"].resolved_commit
    error_message = "a registry subdirectory must report its package's commit"
  }

  assert {
    condition     = module.manifest.manifest.modules["registry_subdir"].subdir == "exports"
    error_message = "registry subdir: wrong subdir"
  }
}

run "archive" {
  command = plan

  assert {
    condition     = module.manifest.manifest.modules["archive"].source_type == "other"
    error_message = "archive: an https archive is not a git source"
  }

  assert {
    condition     = module.manifest.manifest.modules["archive"].resolved_commit == "unknown"
    error_message = "archive: resolved_commit must be unknown for an unclassified source"
  }

  assert {
    condition     = module.manifest.manifest.modules["archive"].subdir == "terraform-null-label-0.25.0"
    error_message = "archive: wrong subdir"
  }

  # No field can be called inapplicable to a source of unknown kind.
  assert {
    condition = alltrue([
      for f in ["subdir", "declared_ref", "ref_type", "resolved_version"] :
      module.manifest.manifest.modules["archive_flat"][f] == "unknown"
    ])
    error_message = "archive: an unclassified source must report unknown, never n/a"
  }
}
