# Security policy

KillingTheRats reads untrusted files by design, so security reports are very welcome.

## Reporting a vulnerability

Please **don't open a public issue**. Use GitHub's private reporting instead:
**Security → Report a vulnerability** on this repository
([direct link](https://github.com/OCode3546/KillingTheRats/security/advisories/new)).

Include what you found, the affected component (app, `hs-agent`, `hs_core`, installer or update feed), the
version or commit, and steps to reproduce. Please don't attach live malware; describe the sample or share a
hash instead.

You can expect an acknowledgement within a week. Fixes go out as a new release, and you'll be credited in the
advisory unless you prefer otherwise.

## In scope

- Memory-safety or logic bugs in `hs_core` or `hs-agent` triggered by a scanned file or an IPC message.
- Ways to bypass `hs-agent`'s token check, path validation or privilege checks.
- Quarantine items that can run or escape the vault.
- Tampering with bundled rules or the update feed that the app doesn't detect.

Detection gaps (a sample ClamAV doesn't catch) are not vulnerabilities; report those to
[ClamAV](https://www.clamav.net/reports/malware).

## Supported versions

Only the latest release gets security fixes while the project is pre-1.0.
