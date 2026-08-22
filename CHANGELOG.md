# Changelog

All notable changes to Nmap Manager are documented here.
This project uses [Semantic Versioning](https://semver.org/).

## [2.0.0] - 2026-08-22

### Added
- Matrix-style digital-rain startup animation resolving into an **SPM** logo.
- Author/repo credit (`Developed by Shawon_Mr6 — github.com/shawon-mr6`) shown at the top of the main banner and on every menu screen header.
- Bilingual (English + simple Bangla/Banglish) **conclusion** section automatically appended to every scan report, explaining host status, open ports, and any NSE vulnerability indicators in plain language.
- Report filenames now always include the scan type and target (e.g. `SYN_Scan_192.168.1.10_2026-08-22_14-05-01.txt`), and each report opens with a metadata header (scan type, target, date, exact command).
- Shared `print_header()` helper used by every menu screen for a consistent, professional boxed look.

### Fixed
- **Critical**: removed a global `IFS=$'\n\t'` override that silently broke word-splitting for the "Custom Nmap Arguments" feature — a multi-flag string (e.g. `-sV -T4 --script vuln`) was being passed to Nmap as a single broken argument instead of separate flags.
- Fixed a `paste -sd', ' -` misuse in the report-summary port list: `paste -s` cycles through each character of a multi-character delimiter string as a *separate* single-char delimiter per line, producing a broken `A,B C,D E` pattern instead of `A, B, C, D, E`. Now joins with a single-char delimiter and expands it afterward.
- `scan_from_file` (target-list scans via `-iL`) no longer appends an empty target argument to the Nmap command.
- `check_dependencies` no longer double-prints the "install nmap" and "install remaining tools" messages when `nmap` is one of several missing dependencies.
- Removed unused `NM_DETECTED_SUBNET` global variable (ShellCheck SC2034).
- `open_report_dir` now backgrounds and disowns `xdg-open` so it can't leave a lingering job warning.
- `load_config` now also ensures the (possibly custom) `NM_DEFAULT_OUTPUT_DIR` exists, not just the default report directory.

### Changed
- Bumped version to 2.0.0 to reflect the intro-animation rework, bilingual reporting, and the IFS bug fix.
- Script now passes `shellcheck` with **zero** warnings (previously had two informational SC2034 notices).

## [1.0.0] - 2026-08-21

### Added
- Initial release: 7-category menu-driven Nmap toolkit (Host Discovery, Port Scanning, Service & Version Detection, OS & Device Detection, Network/Firewall Analysis, NSE Security Scripts, Reports & Advanced Tools).
- Smart input validation for targets, ports, port ranges, and interfaces.
- "Detect My Network" auto-detection.
- Timestamped report saving, scan history, and persistent configuration.
- Root/sudo-aware privileged scan handling.
- Branded startup animation and colored terminal UI.
