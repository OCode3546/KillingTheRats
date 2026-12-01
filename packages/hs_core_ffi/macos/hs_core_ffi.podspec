#
# Builds the C scanner core (../../../core) into the plugin framework.
# The files in Classes/ are one-line forwarders that #include the real sources,
# because CocoaPods cannot reference files outside the pod directory.
#
# libclamav and OpenSSL come from Homebrew during development
# (brew install clamav). Override with CLAMAV_ROOT / OPENSSL_ROOT env vars.
# Phase 9 replaces this with bundled universal dylibs.
#
# A lambda, not `def`: CocoaPods evaluates this file inside its own module,
# where a top-level method isn't callable.
hs_prefix = lambda do |env, formula|
  next ENV[env] if ENV[env] && !ENV[env].empty?
  found = ['/opt/homebrew/opt', '/usr/local/opt'].map { |base| File.join(base, formula) }
                                                .find { |path| File.directory?(path) }
  raise "hs_core_ffi: #{formula} not found. Run `brew install clamav` or set #{env}." unless found
  found
end

# Flutter installs plugins through a symlink (Flutter/ephemeral/.symlinks), so
# paths relative to PODS_TARGET_SRCROOT would leave the repository. Resolve the
# real location of core/ here instead.
core    = File.expand_path('../../../core', File.realpath(File.dirname(__FILE__)))
clamav  = hs_prefix.call('CLAMAV_ROOT', 'clamav')
openssl = hs_prefix.call('OPENSSL_ROOT', 'openssl')
# YARA is optional (Phase 7): without it the YARA layer reports "unsupported".
yara    = begin
  hs_prefix.call('YARA_ROOT', 'yara')
rescue RuntimeError
  nil
end

Pod::Spec.new do |s|
  s.name             = 'hs_core_ffi'
  s.version          = '0.9.0'
  s.summary          = 'KillingTheRats C scanner core (hs_core) for Flutter.'
  s.description      = 'Builds hs_core and links libclamav for dart:ffi.'
  s.homepage         = 'https://example.invalid/killingtherats'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'KillingTheRats' => 'dev@example.invalid' }

  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*.{c,h}'
  s.dependency 'FlutterMacOS'
  s.frameworks       = 'CoreServices', 'CoreFoundation', 'Security', 'ApplicationServices'

  s.platform = :osx, '13.0'
  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'GCC_C_LANGUAGE_STANDARD' => 'gnu11',
    'HEADER_SEARCH_PATHS' => [
      "\"#{core}/include\"",
      "\"#{core}/src\"",
      "\"#{clamav}/include\"",
      "\"#{openssl}/include\"",
      (yara ? "\"#{yara}/include\"" : nil),
    ].compact.join(' '),
    'GCC_PREPROCESSOR_DEFINITIONS' => (yara ? '$(inherited) HS_HAVE_YARA=1' : '$(inherited)'),
    'OTHER_LDFLAGS' => "-L\"#{clamav}/lib\" -lclamav -L\"#{openssl}/lib\" -lcrypto" +
                       (yara ? " -L\"#{yara}/lib\" -lyara" : ''),
  }
end
