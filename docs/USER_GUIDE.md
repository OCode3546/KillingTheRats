# KillingTheRats user guide

KillingTheRats is an extra layer of protection next to Microsoft Defender (Windows) or XProtect (macOS). It
scans files for malware with the ClamAV engine plus its own rules, watches the folders where new files arrive,
and warns you when something looks like ransomware.

- [First start](#first-start)
- [The Dashboard](#the-dashboard)
- [Scanning](#scanning)
- [Real-time protection](#real-time-protection)
- [Ransomware alerts](#ransomware-alerts)
- [When a threat is found](#when-a-threat-is-found)
- [Quarantine](#quarantine)
- [Startup Items](#startup-items)
- [History and reports](#history-and-reports)
- [Settings](#settings)
- [Privacy](#privacy)
- [Troubleshooting](#troubleshooting)

## First start

The welcome screens take a minute:

1. **Welcome.** What the app does.
2. **Virus definitions.** The app downloads ClamAV's signatures (about 250 MB). Nothing can be scanned until
   this finishes, so keep the computer online.
3. **Full Disk Access** (macOS only). Without it, macOS hides Mail, Messages, Safari data and some folders
   from every app. Click **Allow Full Disk Access**, switch KillingTheRats on in System Settings, then come
   back. You can skip this and do it later.
4. **Watch your folders.** Downloads and Desktop are watched by default. Add any folder where new files
   arrive.
5. **First scan.** **Run Quick Scan** checks the places malware usually hides.

KillingTheRats keeps running in the menu bar (macOS) or the system tray (Windows) when you close the window,
so protection stays on. Quit it from the menu-bar or tray icon.

## The Dashboard

The Dashboard shows, at a glance:

- whether you are **protected**, or what needs attention (old signatures, protection off, a threat waiting
  for a decision);
- the **last scan**, the **signature** version and age, and **this month's** totals;
- **recent real-time findings**, each with **Quarantine** and **Ignore** buttons.

Switch sections with **Cmd + 1…7** (macOS) or **Ctrl + 1…7** (Windows).

## Scanning

Open **Scan** and pick one:

| Scan | What it checks | How long |
|---|---|---|
| **Quick scan** | Downloads, Desktop and Documents, plus startup locations and Applications (macOS) or AppData, Temp and the Startup folders (Windows) | A few minutes |
| **Full scan** | Every file on the internal disks | Up to an hour or more the first time |
| **Custom scan** | Files or folders you choose (**Choose files…**, **Choose folder…**, or drag them onto the window) | Depends |

Archives (zip, rar, 7z, …), PDFs and Office files are opened and checked inside. A second Full scan is much
faster: files that have not changed since a clean scan with the same signatures are skipped.

While a scan runs you can leave the screen; **View progress** brings you back. Scheduled scans run at low
priority so they don't slow you down.

## Real-time protection

**Protection** watches your folders and scans every new or changed file a few seconds after it has been
written. Downloads are checked once the browser has finished saving them.

- **Watched folders:** add or remove folders. Watching your whole home folder works, but Downloads, Desktop
  and Documents cover most cases.
- **When a threat is found:** **Notify me** (you decide) or **Quarantine automatically**.
- **Pause:** from the menu-bar or tray icon, until you resume it.

Real-time protection finds a file right after it is written; it cannot stop a program that is already
running. Your built-in antivirus does that.

## Ransomware alerts

Ransomware encrypts your files and asks for money to unlock them. New ransomware is often not in any
signature database yet, so KillingTheRats also watches *how* files change. When many files in your watched
folders are rewritten within seconds and their new contents look encrypted, or a ransom note such as
`HOW_TO_DECRYPT.txt` appears, you get an alert straight away, even while quiet mode holds other
notifications back.

**If you see "Possible ransomware activity":**

1. Ask yourself whether you just did this: encrypting, compressing or converting a batch of files yourself
   can look the same.
2. If not, **disconnect from the internet** (Wi-Fi off, cable out) and **unplug backup drives** so they stay
   safe.
3. Save your work, quit programs you don't recognise and restart the computer.
4. Run a **Full scan**.
5. Restore damaged files from a backup taken *before* the alert. Synced copies (iCloud, OneDrive, Dropbox)
   may already contain the encrypted versions; most of them keep older versions you can go back to.

The alert opens a page with the affected folder and these steps. KillingTheRats does not move or delete
anything on its own here. Turn the alarm off under **Protection → Ransomware** if a program you use often sets
it off.

## When a threat is found

Every finding has a details page (click it in the scan results or History) that explains the detection name
in plain words, shows the file's location and SHA-256 hash, and links to an online search and VirusTotal's
page for that hash. Nothing is uploaded.

- **Threats** are known malware: quarantine them.
- **Suspicious** findings come from YARA rules or heuristics and need your judgment. They are never
  quarantined automatically.
- **EICAR** is a harmless test file. Finding it means the scanner works.

## Quarantine

Quarantined files are encoded and locked away in a private folder, so they can't run or be opened by
accident.

- **Restore** puts a file back where it was (or somewhere you choose) after checking it is unchanged. Only do
  this when you are sure it is safe; it will not be flagged again until signatures change.
- **Delete permanently** removes it for good.

## Startup Items

**Startup Items** lists everything that starts with your computer: login items, launch agents and daemons
(macOS), Run keys, startup folders and scheduled tasks (Windows). Each item shows whether its program is
signed and by whom. Items are flagged when they are unsigned, live in a temporary or hidden folder, or start
a script interpreter. **Scan program** checks one with the scanner. KillingTheRats does not remove startup
items; use System Settings or Task Manager for that.

## History and reports

**History** keeps every scan, scheduled scan and real-time session with what was found and what happened to
it. **Export…** saves the history as CSV (for spreadsheets) or PDF.

## Settings

| Section | What you can change |
|---|---|
| **General** | Start at login, keep running when the window is closed, notifications |
| **Scheduled scans** | Off, daily or weekly Quick scans, and when |
| **Scanning** | Exclusions (folders that are never scanned) and the maximum file size |
| **Performance** | Quiet mode, pause scans on battery or when the battery is low |
| **Detection** | YARA rules (bundled and your own folder), the known-malware hash list, VirusTotal lookups |
| **Signature updates** | How often signatures update (every 4–24 hours), **Update now** |
| **Appearance** | Light, dark or system theme; language (English, Nederlands) |
| **Maintenance** | Scanner process status, clear the scan cache, check for app updates, export/import settings (API keys are left out), save a diagnostics bundle, uninstall |
| **About** | Version, licences and links |

**Quiet mode** holds scheduled scans and notifications while a game or other full-screen app runs, then shows
what you missed. Ransomware alerts are never held back.

## Privacy

KillingTheRats works offline apart from:

- **signature downloads** from ClamAV's mirrors;
- the **MalwareBazaar hash list**, only if you enter a free abuse.ch Auth-Key;
- **VirusTotal lookups**, off by default; only a file's SHA-256 hash is sent, never the file.

Diagnostics bundles are saved to a file you choose and contain logs only.

## Troubleshooting

| Problem | What to do |
|---|---|
| "Virus signatures are missing" | Check the internet connection, then **Signature updates → Update now**. |
| Scans skip many files on macOS | Give KillingTheRats **Full Disk Access** in System Settings → Privacy & Security. |
| "Restarting protection…" banner | The scanning engine stopped (for example after reading a malformed file) and is being restarted. If it stays, quit and reopen the app. |
| A file you trust is flagged | Check its details page. If you are sure, restore it from Quarantine and add its folder to **Exclusions**. Report false positives so they can be fixed. |
| Ransomware alert while you were zipping or encrypting files yourself | That is expected; ignore it. If it happens often, turn the alarm off under **Protection → Ransomware**. |
| Something else | **Settings → Maintenance → Save diagnostics…** and attach the file to an issue on GitHub. |
