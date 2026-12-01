cmake_minimum_required(VERSION 3.20)
project(hs_core VERSION 0.9.0 LANGUAGES C)

option(HS_CORE_SHARED     "Build hs_core as a shared library (used by the Flutter plugin)" OFF)
option(HS_CORE_BUILD_CLI  "Build the hscan command-line tool" ON)
option(HS_CORE_BUILD_TESTS "Build the C tests" ON)
option(HS_CORE_BUILD_AGENT "Build hs-agent, the separate scanner process" ON)
option(HS_FUZZ            "Build libFuzzer targets (needs a clang with -fsanitize=fuzzer)" OFF)
option(HS_SANITIZE        "Build with AddressSanitizer + UndefinedBehaviorSanitizer" OFF)
option(HS_WERROR          "Treat warnings as errors" OFF)
set(HS_WITH_YARA "AUTO" CACHE STRING "Link libyara for YARA rules: AUTO, ON or OFF")
set(CLAMAV_ROOT "" CACHE PATH "ClamAV prefix (Windows: the unpacked official ClamAV zip)")

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)
set(CMAKE_C_EXTENSIONS ON)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

# ---------------------------------------------------------------- libclamav --
find_package(PkgConfig QUIET)
if(PKG_CONFIG_FOUND AND NOT CLAMAV_ROOT)
  pkg_check_modules(CLAMAV QUIET IMPORTED_TARGET libclamav)
endif()

if(TARGET PkgConfig::CLAMAV)
  set(HS_CLAMAV_TARGET PkgConfig::CLAMAV)
else()
  find_path(CLAMAV_INCLUDE_DIR clamav.h
    HINTS "${CLAMAV_ROOT}/include" "${CLAMAV_ROOT}"
    PATHS /opt/homebrew/include /usr/local/include)
  find_library(CLAMAV_LIBRARY NAMES clamav libclamav
    HINTS "${CLAMAV_ROOT}/lib" "${CLAMAV_ROOT}"
    PATHS /opt/homebrew/lib /usr/local/lib)
  if(NOT CLAMAV_INCLUDE_DIR OR NOT CLAMAV_LIBRARY)
    message(FATAL_ERROR
      "libclamav not found. macOS: brew install clamav. "
      "Windows: set -DCLAMAV_ROOT=<path to ClamAV with include/ and lib/>.")
  endif()
  add_library(hs_clamav UNKNOWN IMPORTED)
  set_target_properties(hs_clamav PROPERTIES
    IMPORTED_LOCATION "${CLAMAV_LIBRARY}"
    INTERFACE_INCLUDE_DIRECTORIES "${CLAMAV_INCLUDE_DIR}")
  set(HS_CLAMAV_TARGET hs_clamav)
endif()

# ClamAV >= 1.5 verifies database signatures with the root certificate in a
# "certs" folder; on Windows libclamav looks next to the executable. The core
# also looks there (engine.c), so Windows builds copy it next to every program
# that loads signatures.
find_path(HS_CLAMAV_CERTS_PARENT NAMES certs/clamav.crt
  HINTS "${CLAMAV_ROOT}" "${CLAMAV_ROOT}/etc" "${CLAMAV_ROOT}/etc/clamav"
  PATHS /opt/homebrew/etc/clamav /usr/local/etc/clamav /etc/clamav
  NO_DEFAULT_PATH)
function(hs_stage_certs target)
  if(WIN32 AND HS_CLAMAV_CERTS_PARENT)
    add_custom_command(TARGET ${target} POST_BUILD
      COMMAND ${CMAKE_COMMAND} -E copy_directory "${HS_CLAMAV_CERTS_PARENT}/certs" "$<TARGET_FILE_DIR:${target}>/certs")
  endif()
endfunction()

# ---------------------------------------------------------------- OpenSSL ----
# Use the same OpenSSL that Homebrew's libclamav links against.
if(APPLE AND NOT OPENSSL_ROOT_DIR)
  execute_process(COMMAND brew --prefix --installed openssl
    OUTPUT_VARIABLE _hs_ossl OUTPUT_STRIP_TRAILING_WHITESPACE ERROR_QUIET)
  if(_hs_ossl AND EXISTS "${_hs_ossl}")
    set(OPENSSL_ROOT_DIR "${_hs_ossl}")
  endif()
endif()
find_package(OpenSSL REQUIRED COMPONENTS Crypto)

# ---------------------------------------------------------------- libyara ----
# Optional (Phase 7). macOS: brew install yara. Windows: vcpkg install yara,
# or set YARA_ROOT to a folder with include/ and lib/.
set(YARA_ROOT "" CACHE PATH "libyara prefix")
set(HS_YARA_TARGET "")
if(NOT HS_WITH_YARA STREQUAL "OFF")
  if(PKG_CONFIG_FOUND AND NOT YARA_ROOT)
    pkg_check_modules(YARA QUIET IMPORTED_TARGET yara)
  endif()
  if(TARGET PkgConfig::YARA)
    set(HS_YARA_TARGET PkgConfig::YARA)
  else()
    find_path(YARA_INCLUDE_DIR yara.h HINTS "${YARA_ROOT}/include" PATHS /opt/homebrew/include /usr/local/include)
    find_library(YARA_LIBRARY NAMES yara libyara HINTS "${YARA_ROOT}/lib" PATHS /opt/homebrew/lib /usr/local/lib)
    if(YARA_INCLUDE_DIR AND YARA_LIBRARY)
      add_library(hs_yara UNKNOWN IMPORTED)
      set_target_properties(hs_yara PROPERTIES
        IMPORTED_LOCATION "${YARA_LIBRARY}"
        INTERFACE_INCLUDE_DIRECTORIES "${YARA_INCLUDE_DIR}")
      set(HS_YARA_TARGET hs_yara)
    endif()
  endif()
  if(NOT HS_YARA_TARGET AND HS_WITH_YARA STREQUAL "ON")
    message(FATAL_ERROR "libyara not found (HS_WITH_YARA=ON). macOS: brew install yara.")
  endif()
endif()
if(HS_YARA_TARGET)
  message(STATUS "hs_core: YARA support on")
else()
  message(STATUS "hs_core: YARA support off")
endif()

# ---------------------------------------------------------------- hs_core ----
set(HS_CORE_SOURCES
  src/engine.c
  src/scan.c
  src/hash.c
  src/quarantine.c
  src/watch.c
  src/layers.c
  src/startup.c
  src/cache.c
  src/behavior.c)
if(WIN32)
  list(APPEND HS_CORE_SOURCES src/platform/sys_win.c src/platform/walk_win.c src/platform/watch_win.c
       src/platform/startup_win.c src/platform/display_win.c)
elseif(APPLE)
  list(APPEND HS_CORE_SOURCES src/platform/sys_posix.c src/platform/walk_posix.c src/platform/watch_mac.c
       src/platform/startup_mac.c src/platform/display_mac.c)
else()
  list(APPEND HS_CORE_SOURCES src/platform/sys_posix.c src/platform/walk_posix.c src/platform/watch_none.c
       src/platform/startup_none.c src/platform/display_none.c)
endif()

if(NOT WIN32)
  set(THREADS_PREFER_PTHREAD_FLAG ON)
  find_package(Threads REQUIRED)
endif()

function(hs_core_setup target)
  target_include_directories(${target}
    PUBLIC  ${CMAKE_CURRENT_SOURCE_DIR}/include
    PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src)
  target_compile_definitions(${target} PRIVATE HS_CORE_VERSION="${PROJECT_VERSION}")
  # clamav.h includes <openssl/ssl.h>, so OpenSSL headers are part of the public interface.
  target_link_libraries(${target} PUBLIC ${HS_CLAMAV_TARGET} OpenSSL::Crypto)
  if(HS_YARA_TARGET)
    target_link_libraries(${target} PRIVATE ${HS_YARA_TARGET})
    target_compile_definitions(${target} PRIVATE HS_HAVE_YARA)
  endif()
  if(APPLE)
    target_link_libraries(${target} PRIVATE "-framework CoreServices" "-framework CoreFoundation"
                          "-framework Security" "-framework ApplicationServices")
  endif()
  if(NOT WIN32)
    target_link_libraries(${target} PUBLIC Threads::Threads)
  endif()
  if(UNIX AND NOT APPLE)
    target_link_libraries(${target} PRIVATE m) # log2 in behavior.c
  endif()
  if(WIN32)
    target_link_libraries(${target} PRIVATE bcrypt wintrust crypt32 ole32 oleaut32 shell32 uuid taskschd advapi32)
    target_compile_definitions(${target} PRIVATE _CRT_SECURE_NO_WARNINGS UNICODE _UNICODE)
  endif()
endfunction()

if(HS_CORE_SHARED)
  add_library(hs_core SHARED ${HS_CORE_SOURCES})
  target_compile_definitions(hs_core PRIVATE HS_CORE_BUILDING_SHARED)
  set_target_properties(hs_core PROPERTIES C_VISIBILITY_PRESET hidden)
  set(HS_STATIC_CORE hs_core_static)
  if(HS_CORE_BUILD_AGENT OR HS_FUZZ)
    # The agent and fuzzers use internal symbols, so they link a static copy.
    add_library(hs_core_static STATIC ${HS_CORE_SOURCES})
    hs_core_setup(hs_core_static)
  endif()
else()
  add_library(hs_core STATIC ${HS_CORE_SOURCES})
  set(HS_STATIC_CORE hs_core)
endif()
hs_core_setup(hs_core)

function(hs_warnings target)
  if(MSVC)
    target_compile_options(${target} PRIVATE /W4)
    if(HS_WERROR)
      target_compile_options(${target} PRIVATE /WX)
    endif()
  else()
    target_compile_options(${target} PRIVATE -Wall -Wextra -Wshadow -Wno-unused-parameter)
    if(HS_WERROR)
      target_compile_options(${target} PRIVATE -Werror)
    endif()
  endif()
endfunction()

function(hs_sanitize target)
  if(HS_SANITIZE AND NOT MSVC)
    target_compile_options(${target} PRIVATE -fsanitize=address,undefined -fno-omit-frame-pointer -g)
    target_link_options(${target} PRIVATE -fsanitize=address,undefined)
  endif()
endfunction()

hs_warnings(hs_core)
hs_sanitize(hs_core)
if(HS_SANITIZE AND NOT MSVC)
  target_link_options(hs_core INTERFACE -fsanitize=address,undefined)
endif()
if(TARGET hs_core_static AND NOT HS_STATIC_CORE STREQUAL "hs_core")
  hs_warnings(hs_core_static)
  hs_sanitize(hs_core_static)
endif()

# ---------------------------------------------------------------- agent ------
# Protocol code is a library of its own so the tests and fuzzers can use it.
add_library(hs_agent_proto STATIC agent/json.c agent/proto.c)
target_include_directories(hs_agent_proto PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/agent)
if(NOT WIN32 AND NOT APPLE)
  target_link_libraries(hs_agent_proto PUBLIC m)
endif()
hs_warnings(hs_agent_proto)
hs_sanitize(hs_agent_proto)

if(HS_CORE_BUILD_AGENT)
  add_executable(hs-agent agent/agent.c)
  target_link_libraries(hs-agent PRIVATE ${HS_STATIC_CORE} hs_agent_proto)
  target_include_directories(hs-agent PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src)
  target_compile_definitions(hs-agent PRIVATE HS_CORE_VERSION="${PROJECT_VERSION}")
  if(WIN32)
    target_link_libraries(hs-agent PRIVATE ws2_32)
    target_compile_definitions(hs-agent PRIVATE _CRT_SECURE_NO_WARNINGS)
  endif()
  hs_warnings(hs-agent)
  hs_sanitize(hs-agent)
  hs_stage_certs(hs-agent)
endif()

# ---------------------------------------------------------------- fuzzing ----
# cmake -S core -B core/build-fuzz -DHS_FUZZ=ON -DCMAKE_C_COMPILER=$(brew --prefix llvm)/bin/clang
if(HS_FUZZ)
  add_subdirectory(fuzz)
endif()

# ---------------------------------------------------------------- CLI --------
if(HS_CORE_BUILD_CLI)
  add_executable(hscan cli/hscan.c)
  target_link_libraries(hscan PRIVATE hs_core)
  if(HS_CORE_SHARED AND WIN32)
    target_compile_definitions(hscan PRIVATE HS_CORE_USING_SHARED)
  endif()
  hs_warnings(hscan)
  hs_sanitize(hscan)
  hs_stage_certs(hscan)
endif()

# ---------------------------------------------------------------- tests ------
if(HS_CORE_BUILD_TESTS)
  enable_testing()
  add_subdirectory(tests)
endif()
