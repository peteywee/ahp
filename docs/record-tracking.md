# AHP request and reply tracking · 2026-12-24

The Linux receipt for 87714bb confirms the request generator and watcher, with 19 unsent drafts. The logged counts are 269 county accounts, 98 campuses, 110 centers, 94 home operations and 103 parks. The 193 county searches and 26 holds remain private. The original estimate clause does not explicitly set the authorized budget to zero. The generator records only what it sent, always zero.

The new installer uses a separate local register under ~/.local/state/ahp-evidence/tracking. No files are sent. No external accounts, existing services, PostGIS objects, archives or backup settings are changed by the Linux code. The audit replays the evidence and verifies every ZIP member against reconstructed output. Four workers check draft bodies, identifiers, row counts and duplicates. The register serializes writes. Only the new prepared copies include the explicit $0 ceiling. A request may create obligations even if it contains a spending limit. Review the specific custodian's submission terms first and do not submit if free handling is uncertain.

## Route review

| Custodian | Expected entries | Method |
|---|---:|---|
| Tarrant County | 269 | County public information email, index fields only |
| City of Arlington | 103 | City portal, exterior exhibits only |
| HHSC centers | 110 | CCR public records email, no interiors |
| HHSC home operations | 94 | Separate email, administrative status only |
| Arlington ISD | 63 | Public information form |
| Mansfield ISD | 17 | Digital request form |
| Kennedale ISD | 1 | District form |
| Hurst-Euless-Bedford ISD | 1 | District form |
| Great Hearts Texas | 1 | Request form, recheck published policy date |
| Uplift Education | 3 | Email |
| International Leadership of Texas | 2 | Email |
| Trinity Basin Preparatory | 1 | Email |
| Arlington Classics Academy | 1 | Email |
| Texas Leadership Public Schools | 1 | Email |
| Jean Massieu Academy | 1 | Email |
| Manara Academy | 1 | Hold pending delivery method check |
| Newman International Academy | 3 | Hold pending department confirmation |
| Premier High Schools | 1 | Hold pending operator confirmation |
| UT University Charter School | 1 | Hold pending campus custodian confirmation |

These counts describe the initial configuration. The signed-in user's archive determines actual rows. Official school routing pages are in request-routes.json. The other source pages are [Tarrant County](https://www.tarrantcountytx.gov/content/main/en/county/website-use/public-information-act.html), [City](https://www.arlingtontx.gov/Government/Records) and [HHSC](https://fhb.hhs.texas.gov/handbooks/child-care-regulation-handbook/8100-information-general-release).

## Operator workflow

After installation use this command in the Linux terminal.

```bash
tracker="$HOME/.local/share/ahp-track/current/bin/track"
/usr/bin/python3 -IB "$tracker" status
```

- The archive watcher runs stage on publication. Stage prepares private unsent .eml or .txt copies. The original archive stays unchanged. Check audit.json for the current IDs, channels and routes. Never send the ZIP. Preserve the ID in the subject. Add required contact details in the submission client only. No recipient is treated as having agreed to free handling.
- Retain originals in prepared. Export an actual sent message with its reference, Date, From and Message-ID. Use `/usr/bin/python3 -IB "$tracker" sent AHP-0123456789ABCDEF /absolute/path/sent.eml` with the real ID. This is self-reported correspondence evidence, not delivery confirmation.
- Save received .eml copies to ~/.local/state/ahp-evidence/tracking/inbox. The inbox watcher indexes the subject token. For a portal acknowledgment without a token, use `/usr/bin/python3 -IB "$tracker" reply AHP-0123456789ABCDEF /absolute/path/receipt.eml`. Only link messages you have verified. File hashes suppress duplicates. The register does not authenticate senders or read attachments.
- A fee keyword, quoted fee language or a named attachment can cause a conservative FEE_HOLD. It persists through later responses. Manually inspect all correspondence and deadlines, even REPLY_REVIEW. No automatic follow-ups, fee acceptance, payment, case closure or boundary promotion. Gmail notifications are separate and do not populate this ledger.
- A repeated ID or previously reserved row blocks fresh preparation. If a batch changes, inspect OVERLAP_HOLD privately. Keep cases.sqlite and its working directory together. The database backup does not cover this directory. No tracker operation removes history. If either watcher fails, inspect the unit journal and rerun the affected service.
