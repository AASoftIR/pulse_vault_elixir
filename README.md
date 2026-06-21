# PulseVault

**Local-first data loss prevention for humans.**

PulseVault turns any ordinary folder into a recoverable timeline: it scans files, stores content-addressed deduplicated backups, detects changes, finds duplicates, verifies its own tamper-evident ledger, and restores snapshots when something goes wrong.

It is intentionally **not** another CRUD web dashboard. It is a practical OTP project that uses Elixir where Elixir is actually strong: supervised processes, concurrent hashing, fault isolation, immutable snapshots, ETS indexing, and message-driven watch loops.

## Why this matters

People lose files because of accidental deletes, broken edits, bad sync tools, malware, wrong copy/paste, USB corruption, or “I thought it was backed up.” PulseVault gives you a local safety net with no cloud account, no database server, no JavaScript build step, and no Hex dependencies.

## Features

- Concurrent SHA-256 scanning with `Task.Supervisor`
- Deduplicated content-addressed blob store
- Immutable snapshots of a folder over time
- Change detection: added, modified, deleted
- Duplicate content detection
- Static offline HTML reports
- Fast latest-snapshot search with supervised ETS index
- Restore any snapshot into a rescue folder
- Tamper-evident append-only ledger
- Interval watcher implemented as a GenServer
- Works on Windows PowerShell
- Zero external dependencies

## Setup on Windows

Install Elixir from the official installer, then restart PowerShell.

Check:

```powershell
elixir -v
mix -v
```

Then inside this project:

```powershell
mix compile
mix test
```

No `mix deps.get` is needed because this project has no external dependencies.

## Fast demo

```powershell
mix setup
```

This creates sample files, scans them, and generates a demo vault.

Open the generated report printed in the terminal. It will be inside:

```text
demo_vault\reports\
```

## Real usage

Create a vault for an important folder:

```powershell
mix pulse.scan --source "C:\Users\USER\Documents" --vault "C:\Users\USER\PulseVault" --report
```

Search the latest snapshot:

```powershell
mix pulse.find --vault "C:\Users\USER\PulseVault" passport
mix pulse.find --vault "C:\Users\USER\PulseVault" .pdf
mix pulse.find --vault "C:\Users\USER\PulseVault" code
```

List snapshots:

```powershell
mix pulse.snapshots --vault "C:\Users\USER\PulseVault"
```

Restore the latest snapshot:

```powershell
mix pulse.restore --vault "C:\Users\USER\PulseVault" --to "C:\Users\USER\Desktop\rescue_latest"
```

Restore a specific snapshot:

```powershell
mix pulse.restore --vault "C:\Users\USER\PulseVault" --snapshot 20260621_034455123456Z --to "C:\Users\USER\Desktop\rescue_old"
```

Verify vault health:

```powershell
mix pulse.doctor --vault "C:\Users\USER\PulseVault"
```

Keep scanning every 60 seconds:

```powershell
mix pulse.watch --source "C:\Users\USER\Documents" --vault "C:\Users\USER\PulseVault" --every 60
```

Stop watcher with `Ctrl+C` twice.

## Suggested safe first run

Do not start with your whole `C:\Users\USER` folder. Start with one small folder:

```powershell
mkdir C:\Users\USER\Desktop\vault_test
copy C:\Users\USER\Documents\somefile.txt C:\Users\USER\Desktop\vault_test\
mix pulse.scan --source "C:\Users\USER\Desktop\vault_test" --vault "C:\Users\USER\Desktop\vault_test_backup" --report
```

Then edit/delete files in `vault_test`, scan again, and open the report.

## How it teaches real Elixir

| Elixir idea | Where it appears |
|---|---|
| OTP application | `PulseVault.Application` |
| Supervision tree | starts Task.Supervisor, Registry, and MemoryIndex |
| Concurrent tasks | `PulseVault.Scanner` hashes many files concurrently |
| GenServer | `PulseVault.MemoryIndex`, `PulseVault.Watcher` |
| ETS | latest-snapshot fast search index |
| Registry | names watcher processes safely |
| Pattern matching | CLI tasks, ledger verification, scan result handling |
| Immutable data | snapshots are immutable maps persisted to disk |
| Streams | file hashing and ledger reading |
| Binary/crypto work | SHA-256 file hashes and ledger hash chain |
| Mix tasks | all user commands live in `lib/mix/tasks` |

## GitHub push

```powershell
git init
git add .
git commit -m "Add PulseVault Elixir project"
git branch -M main
git remote add origin https://github.com/YOUR_USERNAME/pulse_vault.git
git push -u origin main
```

## Next upgrade ideas

- Add encryption using Erlang `:crypto.crypto_one_time_aead`
- Add ignore rules like `.gitignore`
- Add snapshot pruning policy
- Add LAN vault replication using distributed Erlang
- Add a Phoenix LiveView dashboard later, after the CLI engine is solid
- Turn it into a standalone Windows executable with `mix release`

## Warning

PulseVault is a learning project and a useful local safety net, not a replacement for serious multi-device backups. Keep at least one external/offsite backup for truly important data.
