# Bundled YARA rules

KillingTheRats runs these rules on every file that ClamAV finds clean (manual
scans and real-time protection), followed by the rules in the user rules folder
(`<app data>/rules/user/`).

- `ktr_test.yar`: self-test. A file that starts with `KTR-YARA-SELF` directly
  followed by `TEST-7f3a91c2` is reported as `YARA.KTR.TestMarker`.
- `ktr_suspicious.yar`: a few narrow patterns, reported as **Suspicious**.

## Writing rules

- Each file is compiled on its own; a file with an error is skipped and the
  error is shown in Settings → Detection.
- `meta: severity = "suspicious"` reports a match as Suspicious (needs your
  judgment) instead of Threat. Suspicious files are never quarantined
  automatically.
- `meta: threat_name = "..."` sets the name shown in results (default
  `YARA.<rule name>`).
- Broad community rule sets cause many false positives. Add rules one at a
  time and scan a few folders you trust first.
