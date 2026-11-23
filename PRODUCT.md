# Product

<!-- impeccable:product-schema 1 -->

## Platform

android

## Users

Owners and managers of Tunisian small and medium enterprises (SMEs). They are not
accountants: they handle supplier invoices themselves, often on the go, on their
phone. Their job is to turn paper or PDF invoices into structured, verified data
and export it in the official TEIF XML format for the El Fatoora e-invoicing
mandate (2026 Finance Law, Article 53), without manual re-typing.

## Product Purpose

Invoice Scanner lets a user photograph, pick or upload an invoice, extracts its
data automatically (Docling layout analysis + RapidOCR + a Groq-hosted LLM),
lets the user review and correct it, then marks it verified and exports TEIF
XML. Success: an invoice goes from paper to verified, exportable data in a few
minutes, with the user confident the numbers are right.

## Positioning

An affordable, phone-first alternative between the manual government portal
(El Fatoora, all data typed by hand) and enterprise expense platforms (e.g.
Expensya) priced for mid-market companies. It is tuned to Tunisian invoices:
French-language documents, Matricule Fiscal, TVA, amounts in TND with comma
decimals.

## Operating Context

- Capture: camera scan, gallery image or file (JPEG, PNG, PDF up to 10 MB).
- Processing is asynchronous (30 to 90 s per invoice). The list updates by push
  notification (FCM); invoices move through statuses: pending, processing,
  completed, failed, verified, rejected.
- Human-in-the-loop is mandatory: the user reviews AI-extracted fields
  (vendor, buyer, Matricule Fiscal, dates, totals, TVA, line items), corrects
  them, then verifies. Export to TEIF XML is only offered after verification.
- Documents are French-language Tunisian invoices; amounts in TND.

## Capabilities and Constraints

- Auth: email/password sign-up and login (JWT access + refresh tokens). Google
  sign-in button exists in the UI; its backend support is not confirmed.
- Dashboard: invoice list with status filter, pull to refresh; add-invoice sheet
  (Scan, Gallery, Files) with optional cropping.
- Invoice details: extracted data, line items, document preview (image/PDF),
  edit form, verify, delete, export XML, share.
- Profile: name, email, role, avatar upload, invoice count, total expenses in
  TND, status breakdown, edit profile, change password, logout, delete account.
- Flutter (Material 3) with Riverpod and Dio; backend FastAPI on AWS at
  https://invoicesapp.software.
- Android is the only configured target (Firebase/FCM is Android-only). A web
  build exists only for local UI testing; uploads do not work there yet.

## Brand Commitments

- Product name: "Invoice Scanner" (binding).
- Nothing else is binding: colors, typography, iconography and layout may be
  replaced.

## Evidence on Hand

- Real Tunisian sample invoices used in testing (see the project report).
- No testimonials, customer logos, user counts or benchmarks exist; do not
  invent any.

## Product Principles

1. Trust the numbers: extracted values, totals and statuses must be easy to
   check against the original document.
2. One-handed and fast: capture and review fit a busy owner's phone use.
3. Status is always clear: every invoice shows where it is in the pipeline and
   what the user should do next.
4. Compliance without jargon: TEIF/El Fatoora outcomes in plain words.
