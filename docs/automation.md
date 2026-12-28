# Offline checks for the import rehearsal

Updated 2026-12-25 CT. Run as the Linux user who owns the consolidated release at `~/ahp/current`. Use the Debian 13 dependencies described in the README and python3-gdal. Reserve at least 2 GiB on the state filesystem. Keep the existing release and the permanent database separate.

## Enable once

From a reviewed checkout containing the automation, run the following. The installer extracts the chosen commit into a private versioned directory. It checks installed files against Git objects. The working tree and branch remain unchanged.

```bash
rev=$(git rev-parse HEAD) &&
git show "$rev:bin/enable-auto" | bash -s -- "$rev"
```

The installer runs an immediate offline check. The daily pipeline handles scheduling. No automatic Git pulls or database promotions.

## Inspect or repeat

```bash
~/.local/bin/ahp status
~/.local/bin/ahp check
~/.local/bin/ahp run
```

Status displays the recorded outcome. Check hashes the pinned inputs and validates the saved receipt before reusing a pass. Run forces a new rehearsal. A changed or unsupported source fails closed. A changed runtime, absent receipt or earlier failure triggers a fresh attempt once inputs are valid. Concurrent attempts exit BUSY. The schema suite and rehearsal run in separate temporary clusters. Application SQL stages retain the 24-second backend timeout. The overall service has a nine-minute limit. An interrupted run can leave RUNNING and temporary files until checked. No interrupted run qualifies as PASS.

Private results live in `~/.local/state/ahp-check`. The atomic latest.json records the last attempt and distinguishes last_checked_utc from the completed run time. A successful dated directory contains receipt.json. Inspect schema.log and rehearsal.log for failures. Keep logs private. A PASS still includes the 61 known geometry exceptions. Review durable storage and acquisition timestamps separately before a permanent import.

## Disable

See [pipeline scheduling](pipeline.md) for how to pause all scheduled jobs.

## Verification

Debian amd64 completed all 35 schema checks and the full 220,093-row disposable run. Unchanged input reused the verified receipt. A modified manifest produced BLOCKED and a concurrent attempt returned BUSY. Unit files passed systemd-analyze verify. Scheduler installation and repeat installation were exercised using command doubles, including preservation of a pre-existing cron entry. Host scheduling and the ARM64 rehearsal require local verification.

## Recover missing inputs locally

Starting 2026-12-24, check and run preflight the pinned manifest and all existing rehearsal inputs. When a required file is absent, the runner searches for arlington-public-data-v0.6.0-2026-12-23.zip in ~/projects/arlington-public-data-v0.2.0, ~/projects and ~/ahp. It requires the original archive SHA-256 and every recovered member hash. Missing inputs are staged on the same filesystem and installed with no replacement. A changed existing file blocks the preflight. A successful restoration forces a new rehearsal. Status never writes project inputs.

The original archive, permanent database and Git checkout stay untouched. Stop the timer before deliberately removing pinned inputs. From the reviewed checkout, run just the five recovery tests with `/usr/bin/python3 -B -m unittest discover -s tests -p 'test_recovery.py' -v`. For the full release checks, follow [AHP safeguards](safeguards.md).

A disposable copy of the pinned v0.6 release reproduced the missing inventory. Recovery restored the exact 54,539,904-byte file and verified every pinned input. Recheck the ARM64 host after installing this revision.
