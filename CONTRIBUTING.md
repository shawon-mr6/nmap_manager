# Contributing to Nmap Manager

Thanks for considering a contribution! This project is a single, self-contained Bash script, so the workflow is intentionally simple.

## Getting started

```bash
git clone https://github.com/shawon-mr6/nmap-manager.git
cd nmap-manager
chmod +x nmap-manager.sh
./nmap-manager.sh
```

## Before opening a Pull Request

1. **Lint your changes**:
   ```bash
   shellcheck nmap-manager.sh
   ```
   The script currently passes with **zero** warnings — please keep it that way.

2. **Check syntax**:
   ```bash
   bash -n nmap-manager.sh
   ```

3. **Test manually** against a system you own or control (e.g. `127.0.0.1` or a local VM) — never test scan behavior against a third-party target.

4. Keep new features consistent with the existing structure:
   - Each menu is its own function (`*_menu`).
   - Every Nmap invocation goes through `run_scan()` (or `save_report_extra_formats()`), building the command as a Bash **array** — never with `eval` or unquoted string concatenation.
   - New user input must go through a `validate_*` / `prompt_*` helper; don't accept raw freeform input that gets passed straight to a shell command.
   - Anything genuinely destructive or exploit-oriented does not belong in the default menu.

## Reporting bugs / requesting features

Please open an issue with:
- Your OS/distro and Bash version (`bash --version`)
- The exact menu path you took (e.g. "Port Scanning → SYN Scan")
- What you expected vs. what happened
- Relevant output (redact any sensitive IPs/hostnames if needed)

## Code of conduct

Be respectful, and remember this tool is meant for **authorized** security testing only — please keep examples, issues, and PR discussions aligned with that scope.
