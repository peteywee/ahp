# Future Arlington site

Planning only · 2026-12-24 CT

Start with an internal, read-only workspace. An operator filters Arlington housing by area and type, switches between a street map and a keyboard-accessible list without losing filters, and opens a record by stable ID to inspect evidence. Show apartment complexes as groups and individually addressed mobile homes or lots with park affiliation where known. Leave other municipalities blank.

Show source date, snapshot ID, coverage gaps and reason for review alongside each result. Provide a review queue for uncertain geometry and ambiguous matches. Distinguish missing, stale, unavailable and empty data. Never turn missing coverage into a clear result or a modeled distance into individual eligibility.

Keep the engine independent of the UI. A future authenticated service should expose versioned, paginated responses from allowlisted read-only views. Include stable property and parcel IDs, rule version, run time, evidence dates and uncertainty when available. Keep credentials, raw rows, personal details and sensitive coordinates off the client. Any public view needs a separate disclosure review and aggregate-only design.

Before implementation decide audience, access roles, map licensing, hosting, refresh policy and export limits. Test with synthetic fixtures for jurisdiction boundaries, stale coverage, missing geometry, consistent map/list totals, keyboard use and small screens. No frontend dependencies, API, hosting or screening changes in this release.
