# Windows build of the hs_core FFI plugin. Invoked by the Flutter app's CMake.
#
# Needs, before `flutter build windows` / `flutter run -d windows`:
#   CLAMAV_ROOT       folder with include\clamav.h, libclamav.lib and the
#                     runtime DLLs (libclamav.dll, libcrypto-3-x64.dll, ...)
#   OPENSSL_ROOT_DIR  OpenSSL with headers + import libs (e.g. vcpkg's
#                     installed\x64-windows) if CMake can't find it.
cmake_minimum_required(VERSION 3.20)

set(PROJECT_NAME "hs_core_ffi")
project(${PROJECT_NAME} LANGUAGES C CXX)

add_subdirectory("${CMAKE_CURRENT_SOURCE_DIR}/../src" "${CMAKE_CURRENT_BINARY_DIR}/shared")

# Every DLL next to libclamav is a runtime dependency (OpenSSL, zlib, ...).
# freshclam.exe is bundled next to the app so it can update signatures
# (Phase 4); it uses the same DLLs.
set(_hs_runtime_dlls "")
set(_hs_freshclam "")
if(CLAMAV_ROOT)
  file(GLOB _hs_runtime_dlls "${CLAMAV_ROOT}/*.dll" "${CLAMAV_ROOT}/bin/*.dll")
  file(GLOB _hs_freshclam "${CLAMAV_ROOT}/freshclam.exe" "${CLAMAV_ROOT}/bin/freshclam.exe"
                          "${CLAMAV_ROOT}/tools/clamav/freshclam.exe")
endif()
# YARA from vcpkg (yara.dll and its own dependencies, e.g. jansson).
set(_hs_yara_dlls "")
if(NOT YARA_ROOT AND DEFINED ENV{YARA_ROOT})
  set(YARA_ROOT "$ENV{YARA_ROOT}")
endif()
if(YARA_ROOT)
  file(GLOB _hs_yara_dlls "${YARA_ROOT}/bin/yara*.dll" "${YARA_ROOT}/bin/libyara*.dll" "${YARA_ROOT}/bin/jansson*.dll"
                          "${YARA_ROOT}/bin/libmagic*.dll")
endif()
if(NOT _hs_freshclam)
  message(WARNING "freshclam.exe not found under CLAMAV_ROOT; signature updates will look for it at runtime.")
endif()

# ClamAV's certs folder (database signature root certificate) is installed
# next to the app by app/windows/CMakeLists.txt: here CMAKE_INSTALL_PREFIX is
# not the bundle yet, and a relative DESTINATION would not resolve Flutter's
# $<TARGET_FILE_DIR:...> prefix. HS_CLAMAV_CERTS_PARENT is a cache variable.
if(NOT HS_CLAMAV_CERTS_PARENT)
  message(WARNING "ClamAV certs folder not found under CLAMAV_ROOT; signature loading may fail.")
endif()

set(hs_core_ffi_bundled_libraries
  $<TARGET_FILE:hs_core>
  $<TARGET_FILE:hs-agent>
  ${_hs_runtime_dlls}
  ${_hs_yara_dlls}
  ${_hs_freshclam}
  PARENT_SCOPE
)
