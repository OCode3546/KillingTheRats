# hs_core_ffi

Flutter FFI plugin that builds the KillingTheRats C core (`../../core`) and exposes it to Dart:

- `ScanWorker` — background isolate that owns the ClamAV engine, streams scan events, supports cancel and reload.
- `HsCore` — quarantine (encoded vault), restore, vault delete and SHA-256 helpers.
- `HsWatcher` — real-time protection: watches folders and scans files once they stop changing.

Bindings in `lib/src/bindings.g.dart` are generated: `dart run ffigen --config ffigen.yaml`.
