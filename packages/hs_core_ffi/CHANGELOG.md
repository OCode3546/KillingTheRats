## 0.3.0

- `HsWatcher` / `ScanWorker.watch`: real-time protection on the C watcher
  (FSEvents on macOS, ReadDirectoryChangesW on Windows), events delivered with
  `NativeCallable.listener`.
- `ScanWorker.reload` builds the new engine on a helper isolate and swaps it in
  under the core's lock; scans and watchers keep running.
- `HsCore.quarantine` returns an `HsVaultEntry` (vault name + SHA-256). Vault
  items are XOR-encoded with a header and verified on restore.

## 0.1.0

- Initial bindings, scan worker isolate and quarantine helpers.
