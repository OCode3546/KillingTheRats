# libFuzzer targets for every parser that reads data from outside the agent:
# the IPC protocol (JSON + requests), agent-state.json, the scan cache file,
# the quarantine vault header, rule manifests and hash-list lines.
#
#   cmake -S core -B core/build-fuzz -DHS_FUZZ=ON -DHS_CORE_BUILD_TESTS=OFF \
#         -DCMAKE_C_COMPILER=$(brew --prefix llvm)/bin/clang
#   cmake --build core/build-fuzz -j
#   core/fuzz/run_all.sh core/build-fuzz 3600     # one hour per target
set(HS_FUZZERS fuzz_json fuzz_request fuzz_state fuzz_cache fuzz_vault_header fuzz_lines)
foreach(f IN LISTS HS_FUZZERS)
  add_executable(${f} ${f}.c)
  target_link_libraries(${f} PRIVATE ${HS_STATIC_CORE} hs_agent_proto)
  target_include_directories(${f} PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/../src)
  target_compile_options(${f} PRIVATE -fsanitize=fuzzer,address,undefined -g -O1)
  target_link_options(${f} PRIVATE -fsanitize=fuzzer,address,undefined)
endforeach()
# The libraries the fuzzers exercise need coverage instrumentation too.
foreach(t ${HS_STATIC_CORE} hs_agent_proto)
  target_compile_options(${t} PRIVATE -fsanitize=fuzzer-no-link,address,undefined -g)
endforeach()
