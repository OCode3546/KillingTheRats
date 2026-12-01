add_executable(hs_core_tests test_core.c)
target_link_libraries(hs_core_tests PRIVATE hs_core hs_agent_proto)
target_include_directories(hs_core_tests PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/../src)
hs_stage_certs(hs_core_tests)
if(HS_CORE_SHARED AND WIN32)
  target_compile_definitions(hs_core_tests PRIVATE HS_CORE_USING_SHARED)
endif()
target_compile_definitions(hs_core_tests PRIVATE HS_RULES_DIR="${CMAKE_CURRENT_SOURCE_DIR}/../../rules/yara")
if(HS_YARA_TARGET)
  target_link_libraries(hs_core_tests PRIVATE ${HS_YARA_TARGET}) # internal.h is shared; yara is private to the core
endif()
hs_warnings(hs_core_tests)
hs_sanitize(hs_core_tests)

set(HS_TESTS
  version
  sha256
  clean_file
  eicar
  eicar_in_zip
  unreadable_file
  cancel
  unicode_names
  exclusions
  max_file_size
  symlink_skipped
  missing_root
  missing_db
  quarantine_restore_delete
  vault_name_validation
  vault_encoded
  vault_tamper_detected
  vault_legacy_item
  quarantine_refuses_symlink
  watch_detects_eicar
  watch_default_settle_within_5s
  watch_debounce_many_saves
  watch_growing_file_scanned_once
  watch_ignores_partial_downloads
  watch_auto_quarantine
  watch_notify_and_reload
  watch_missing_folder
  yara_bundled_rules
  yara_custom_rule_and_severity
  yara_bad_file_skipped
  hash_list
  code_signature
  startup_describe
  startup_launchd_dir
  watch_suspicious_not_quarantined
  agent_json
  agent_paths
  agent_requests
  agent_state
  rules_manifest
  bundled_rules_manifest
  vault_header_check
  scan_threads_same_result
  scan_pause
  scan_cache
  fullscreen_query
  behavior_classify
  behavior_tracker
  watch_ransomware_alert
  watch_behavior_ignores_archives
  watch_behavior_off)

foreach(t IN LISTS HS_TESTS)
  add_test(NAME ${t} COMMAND hs_core_tests ${t})
endforeach()
