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
if(NOT YARA_ROOT AND DEFINED ENV{YARA_ROOT})
  set(YARA_ROOT "$ENV{YARA_ROOT}" CACHE PATH "" FORCE)
endif()

# Flutter reaches this file through a plugin symlink (a junction on Windows),
# so a path relative to it doesn't lead back to the repository. Resolve the
# link first, then fall back to the app's own location (app/windows → ../../core).
file(REAL_PATH "${CMAKE_CURRENT_SOURCE_DIR}" _hs_here)
set(HS_CORE_DIR "" CACHE PATH "Path to the KillingTheRats core/ folder")
foreach(_c "${HS_CORE_DIR}" "${_hs_here}/../../../core" "${CMAKE_SOURCE_DIR}/../../core" "${CMAKE_SOURCE_DIR}/../core")
  if(_c AND EXISTS "${_c}/include/hs_core.h")
    get_filename_component(_hs_core "${_c}" ABSOLUTE)
    break()
  endif()
endforeach()
if(NOT _hs_core)
  message(FATAL_ERROR "hs_core_ffi: core/ not found; set -DHS_CORE_DIR=<repo>/core")
endif()
add_subdirectory("${_hs_core}" "${CMAKE_CURRENT_BINARY_DIR}/core")
set_target_properties(hs_core PROPERTIES OUTPUT_NAME "hs_core_ffi")
