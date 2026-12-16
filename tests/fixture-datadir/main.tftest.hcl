run "record_is_complete" {
  command = plan

  assert {
    condition     = sort(keys(module.manifest.manifest.modules)) == tolist(["local", "manifest", "subdir", "tag"])
    error_message = "modules.json was not found under TF_DATA_DIR"
  }

  assert {
    condition     = module.manifest.manifest.modules["tag"].resolved_commit == jsondecode(file("/fx/expected.json")).v1
    error_message = "tag: wrong resolved_commit"
  }

  assert {
    condition     = module.manifest.manifest.modules["subdir"].resolved_commit == jsondecode(file("/fx/expected.json")).v1
    error_message = "subdir: wrong resolved_commit"
  }

  assert {
    condition = module.manifest.manifest.modules["tag"].content_hash == sha256(join("\n", [
      "main.tf:${jsondecode(file("/fx/expected.json")).v1_file}",
      "sub/main.tf:${jsondecode(file("/fx/expected.json")).v1_file}",
    ]))
    error_message = "tag: content_hash was not computed from the absolute module directory"
  }

  assert {
    condition     = module.manifest.manifest.modules["local"].content_hash == sha256("main.tf:${filesha256("modules/local/main.tf")}")
    error_message = "local: wrong content_hash"
  }
}
