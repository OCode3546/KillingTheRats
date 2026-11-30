# Builds ../../../core as the shared library loaded by dart:ffi
# (hs_core_ffi.dll on Windows, libhs_core_ffi.so on Linux).
cmake_minimum_required(VERSION 3.20)
project(hs_core_ffi_library VERSION 0.9.0 LANGUAGES C)

set(HS_CORE_SHARED ON CACHE BOOL "" FORCE)
set(HS_CORE_BUILD_CLI OFF CACHE BOOL "" FORCE)
set(HS_CORE_BUILD_TESTS OFF CACHE BOOL "" FORCE)
# hs-agent (Phase 8) is built alongside and shipped next to the app.
set(HS_CORE_BUILD_AGENT ON CACHE BOOL "" FORCE)

# Let the Flutter build pick these up from the environment.
if(NOT CLAMAV_ROOT AND DEFINED ENV{CLAMAV_ROOT})
  set(CLAMAV_ROOT "$ENV{CLAMAV_ROOT}" CACHE PATH "" FORCE)
endif()
if(NOT OPENSSL_ROOT_DIR AND DEFINED ENV{OPENSSL_ROOT_DIR})
  set(OPENSSL_ROOT_DIR "$ENV{OPENSSL_ROOT_DIR}")
endif()

add_subdirectory("${CMAKE_CURRENT_SOURCE_DIR}/../../../core" "${CMAKE_CURRENT_BINARY_DIR}/core")
set_target_properties(hs_core PROPERTIES OUTPUT_NAME "hs_core_ffi")
