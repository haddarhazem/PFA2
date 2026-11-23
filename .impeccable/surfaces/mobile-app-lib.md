---
version: 1
slug: "mobile-app-lib"
primary_target: "mobile-app/lib"
related_targets: []
---

# Invoice Scanner mobile app (Android)

Scope: the whole Flutter app shell and its four priority screens: login/sign-up,
dashboard (invoice list, filter, add sheet), invoice details (extracted data,
line items, preview, verify, export), profile. Mode: Operate. Light and dark.

Audience and job: SME owner capturing supplier invoices on the phone, checking
the AI-extracted numbers, verifying, exporting TEIF XML. Must stay untouched:
every function, flow, field and API behaviour; Material 3 navigation and
standard controls; the product name "Invoice Scanner".

## Direction contract

THESIS: Whitewash calm for the paperwork, cobalt for what matters. It refuses the
category default of a white card grid with one blue accent and pastel status pills.

OWN-WORLD: Whitewash ground (#F7F8F9) with cobalt (#1E5AA8) owning the top region
of every primary screen; deep night cobalt (#0F2D57) for type on cobalt and the
dark scheme ground; black iron (#101820) for studs and primary text; bougainvillea
(#C2185B) reserved for "needs you" (failed, to review); verified green (#2E7D4F).
Flat surfaces, 1dp hairline dividers, 12dp radius, no gradients, no glass.

STORY: The owner opens the app, reads the month's total and what needs attention,
taps an invoice, checks numbers against the document, verifies, exports.

FIRST VIEWPORT: Dashboard. Cobalt top area: "Invoice Scanner" label, greeting,
month total in large tabular TND numerals, and counts "to review / verified".
Whitewash list below: vendor, date, amount right-aligned in tabular figures, and
the stud row (3 iron studs: uploaded, read, verified; no separate "checked" state exists in the data) ending each row.
Single Scan FAB, bottom navigation bar.

FORM: Bab Sidi Bou, candidate 6 of 7 on the ordered list (re-roll 1). seed:84cad861b6c746b8

FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
