# Nmap Manager

**A professional, menu-driven Nmap toolkit for Kali Linux — one Bash script, zero memorized commands.**

Nmap Manager wraps Nmap's most useful features behind a clean, numbered, interactive terminal menu. Pick a category, pick an option, answer a couple of smart prompts (target, port, interface — only when actually needed), and the tool builds and runs the correct Nmap command for you, then saves a clearly-labeled, timestamped report with a plain-English **+ simple Bangla/Banglish** explanation of what it found.

```
 _   _                          __  __
| \ | |_ __ ___   __ _ _ __    |  \/  | __ _ _ __   __ _  __ _  ___ _ __
|  \| | '_ ` _ \ / _` | '_ \   | |\/| |/ _` | '_ \ / _` |/ _` |/ _ \ '__|
| |\  | | | | | | (_| | |_) |  | |  | | (_| | | | | (_| | (_| |  __/ |
|_| \_|_| |_| |_|\__,_| .__/   |_|  |_|\__,_|_| |_|\__,_|\__, |\___|_|
                      |_|                                |___/
        Advanced Network Scanner  |  v2.0.0  |  by Shawon_Mr6
```

> **Disclaimer**: Only scan systems and networks you own, or have explicit written permission to test. Nmap Manager is built for legitimate security auditing, learning, and authorized penetration testing — not for attacking systems you don't have permission to touch.

---

## Table of Contents

- [Features](#features)
- [Requirements](#requirements)
- [Installation](#installation)
- [Usage](#usage)
- [Menu Overview](#menu-overview)
- [Reports](#reports)
- [Configuration](#configuration)
- [Safety & Security Design](#safety--security-design)
- [Troubleshooting](#troubleshooting)
- [Linting](#linting)
- [Contributing](#contributing)
- [License](#license)

---

## Features

- **Matrix-style startup animation** — a short digital-rain intro that resolves into the **SPM** logo before handing off to the main menu (auto-skipped instantly on non-interactive/piped runs, so it never hangs automation).
- **7 organized scan categories** — Host Discovery, Port Scanning, Service & Version Detection, OS & Device Detection, Network/Firewall Analysis, NSE Security Scripts, and Reports & Advanced Tools.
- **Smart, validated input prompts** — only asks for target / port / port range / interface when a given scan actually needs it, with IPv4, IPv6, CIDR, domain, port, and port-range validation and clear error messages on invalid input.
- **"Detect My Network"** — auto-detects your active interface, local IP, gateway, and subnet, and offers to scan it immediately.
- **Self-describing reports** — every scan is saved to `~/nmap-manager/reports/` as `<ScanType>_<Target>_<timestamp>.txt`. The filename alone tells you what scan it is and which target it covers, and the file itself opens with a metadata header (scan type, target, date, exact command used) so it's unambiguous even if renamed.
- **Bilingual conclusion** — every report ends with a plain-English **and simple Bangla/Banglish** explanation of what the scan actually found (host up/down, how many open ports and which ones, any NSE vulnerability indicators) — written for people who don't want to parse raw Nmap output.
- **Scan history** — a lightweight log of past scans, viewable from the Reports menu.
- **Root/sudo awareness** — only prompts for `sudo` on scan types that actually need raw-socket access (SYN scan, OS detection, UDP scan, etc.); everything else runs unprivileged.
- **Persistent configuration** — default timing template, output directory, color on/off, verbose on/off, and last-used target/interface are remembered between runs (`~/.config/nmap-manager/config`).
- **Professional terminal UI** — colored, boxed section headers with the author credit on every screen, clear status messages (`[*]`, `[+]`, `[!]`, `[x]`), a scan summary + confirmation before anything runs, and graceful `Ctrl+C` handling with an exit confirmation.
- **Safe by design** — see [Safety & Security Design](#safety--security-design).

## Requirements

| Tool | Required | Purpose |
|---|---|---|
| `bash` 4+ | Yes | Script runtime |
| `nmap` | Yes | Scanning engine |
| `awk`, `sed`, `grep` | Yes | Output parsing |
| `ip` (iproute2) | Yes | Network auto-detection |
| `sudo` | Optional | Needed only for privileged scan types |
| `ss` | Optional | Reserved for future use |
| `shellcheck` | Optional | Linting during development |
| `python3` | Optional | More accurate subnet/CIDR math in "Detect My Network" (falls back to a `/24` guess if missing) |

The script checks for all of these automatically on startup and tells you exactly what's missing and how to install it.

## Installation

```bash
git clone https://github.com/shawon-mr6/nmap-manager.git
cd nmap-manager
chmod +x nmap-manager.sh
./nmap-manager.sh
```

Or, if you just downloaded the single script:

```bash
sudo apt update && sudo apt install -y nmap
chmod +x nmap-manager.sh
./nmap-manager.sh
```

## Usage

Just run it — no flags required:

```bash
./nmap-manager.sh
```

You'll see the Matrix-style intro animation resolve into the **SPM** logo, a permission disclaimer, and the main menu:

```
[1] Host Discovery
[2] Port Scanning
[3] Service & Version Detection
[4] OS & Device Detection
[5] Network / Firewall Analysis
[6] NSE Security Scripts
[7] Reports & Advanced Tools
[8] Settings
[0] Exit
```

Pick a category, then a specific scan. The tool asks only for the input it actually needs (e.g. a target IP for most scans, a port for "Specific Port Scan", nothing extra for "Fast Scan"), shows you a summary and the exact Nmap command before running anything, and asks **Start scan? [Y/n]** for confirmation.

### Example

```
Target IP / Domain / CIDR: 192.168.1.10
Timing template T0-T5 [T3]:

╔══════════════════════════════════════════════════════════════════════╗
║ Scan Summary                                                            ║
╚══════════════════════════════════════════════════════════════════════╝
  Target  : 192.168.1.10
  Scan    : SYN_Scan
  Command : sudo nmap -sS -T3 192.168.1.10
────────────────────────────────────────
Start scan? [Y/n]: y
...
Scan Completed
────────────────────────────────────────
  Target     : 192.168.1.10
  Duration   : 4s
  Open Ports : 3
  Report     : ~/nmap-manager/reports/SYN_Scan_192.168.1.10_2026-08-22_14-05-01.txt
```

## Menu Overview

| Category | Highlights |
|---|---|
| **Host Discovery** | Basic/Ping/ARP/ICMP/SYN/ACK/UDP discovery, IPv6 discovery, "Discover Local Network" |
| **Port Scanning** | TCP/SYN/Connect/UDP/Fast/Top-ports/Specific/Range/All-ports/ACK/FIN/NULL/Xmas/SCTP scans |
| **Service & Version Detection** | Service/version detection, HTTP/FTP/SSH/DNS/SMTP/SMB/database enumeration |
| **OS & Device Detection** | OS detection, aggressive OS detection, device/vendor detection, full aggressive scan (`-A`, confirmation required) |
| **Network / Firewall Analysis** | Traceroute, firewall/filter detection, IPv4/IPv6 scans, network inventory |
| **NSE Security Scripts** | Safe/discovery/HTTP/DNS/SMB/FTP/SSH/SSL/auth/vuln script categories, broadcast discovery, script listing, and a validated custom-script option |
| **Reports & Advanced Tools** | Normal/XML/grepable/all-format exports, scan-from-file, target exclusion, verbose/debug modes, timing config, sandboxed custom Nmap arguments, scan history, report directory shortcut |

> **Note on NSE scripts**: only safe / auditing-oriented script categories are exposed in the menu (`safe`, `discovery`, `vuln` for *detection only*, protocol-specific script families, etc.). Destructive or exploit-oriented scripts are intentionally not included in the default menu.

## Reports

Every scan writes a report to `~/nmap-manager/reports/` (configurable in Settings). Filenames are self-describing — scan type, target, and timestamp, all at a glance:

```
SYN_Scan_192.168.1.10_2026-08-22_14-05-01.txt
Custom_Nmap_Arguments_scanme.nmap.org_2026-08-22_14-22-10.txt
```

Each report file contains:

1. A **metadata header** — scan type, target, date/time, and the exact command that was run.
2. The **raw Nmap output**.
3. A **bilingual conclusion** (English + simple Bangla/Banglish) summarizing whether the host responded, how many open ports were found and which ones, and any NSE vulnerability indicators — so the report is useful even to someone skimming it later without deep Nmap knowledge.

## Configuration

Accessible from the main menu → **Settings**, or via **Reports & Advanced Tools → Timing Configuration**. Stored in `~/.config/nmap-manager/config`:

- Default timing template (`T0`–`T5`)
- Default report output directory
- Colors on/off
- Verbose mode on/off
- Last-used interface

## Safety & Security Design

- **No `eval`, ever.** Every Nmap invocation is built as a Bash array and executed directly (`"${cmd[@]}"`), never through string concatenation or `eval`, which eliminates the classic shell-injection risk.
- **No global `IFS` override.** An earlier draft of this tool set `IFS=$'\n\t'` globally, which silently broke word-splitting for the Custom Nmap Arguments feature (a multi-flag string would collapse into one broken argument). This version relies on Bash's default `IFS` plus array-only command construction, which is both correct and safe.
- **Strict target validation** — targets are validated as IPv4, IPv6, CIDR, or domain names, and outright rejected if they contain shell metacharacters (`; & | $ \` ( ) < > \ " '`).
- **Constrained "advanced" inputs** — the Custom NSE Script and Custom Nmap Arguments features (which necessarily accept more freeform input) still reject shell metacharacters before use.
- **Curated NSE menu** — only safe/auditing script categories are exposed by default; nothing destructive or exploit-focused is pre-wired into the menu.
- **Least-privilege by default** — the whole script never force-runs as root; `sudo` is only requested for the specific scan types that need raw-socket access, and only when `sudo` is actually available.
- **Confirmation before every scan** — you always see the exact command and target before anything runs, and "Full Aggressive Scan" (`-A`) requires an extra explicit confirmation because it's intrusive.

## Troubleshooting

**"Nmap is not installed"**
```bash
sudo apt update && sudo apt install -y nmap
```

**"Missing required dependencies: ..."**
The script tells you exactly which package to install, e.g.:
```bash
sudo apt update && sudo apt install -y iproute2
```

**A privileged scan (SYN, OS detection, UDP, etc.) fails or hangs**
Make sure `sudo` is installed and you can authenticate. If you're not running with `sudo`, the script will prompt for your password when needed.

**Colors look wrong / animation looks broken over SSH**
Turn colors off in **Settings → Colors**, or ensure your terminal supports UTF-8 box-drawing characters and ANSI escape codes (any modern terminal, including Kali's default, supports this).

**The intro animation doesn't show**
It's automatically skipped when output isn't an interactive terminal (e.g. running inside a script, cron job, or CI pipeline) — this is intentional, not a bug.

## Linting

```bash
shellcheck nmap-manager.sh
```

The script passes ShellCheck with **zero warnings**.

## Contributing

Issues and pull requests are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md).

## License

Released under the [MIT License](LICENSE).

---

Developed by **Shawon_Mr6** — [github.com/shawon-mr6](https://github.com/shawon-mr6)
