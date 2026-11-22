---
name: Invoice Scanner
description: Whitewash calm for the paperwork, cobalt for what matters.
colors:
  whitewash: "#F7F8F9"
  paper: "#FFFFFF"
  whitewash-sunk: "#EEF1F4"
  black-iron: "#101820"
  iron-muted: "#55606E"
  hairline: "#E1E5EA"
  door-cobalt: "#1E5AA8"
  on-cobalt: "#FFFFFF"
  on-cobalt-muted: "#C9D8EE"
  stud-empty: "#C5CCD5"
  bougainvillea: "#C2185B"
  verified-green: "#2E7D4F"
  cobalt-container: "#DCE6F5"
  outline: "#B4BEC9"
  night-cobalt: "#0F2D57"
  night-surface: "#163A6B"
  night-sunk: "#1B4377"
  night-ink: "#E8EDF3"
  night-ink-muted: "#A9B8CC"
  night-hairline: "#2A4F82"
  night-cobalt-text: "#A4C4EE"
  night-stud-empty: "#4A6A96"
  night-bougainvillea: "#F48FB1"
  night-verified: "#6CC08F"
  night-cobalt-container: "#2A5A9A"
  night-outline: "#5A7BA8"
typography:
  display:
    fontFamily: "Roboto, sans-serif"
    fontSize: "36px"
    fontWeight: 600
    lineHeight: 1.22
    letterSpacing: "-1px"
    fontFeature: "tnum"
  headline:
    fontFamily: "Roboto, sans-serif"
    fontSize: "28px"
    fontWeight: 600
    lineHeight: 1.29
    letterSpacing: "-0.5px"
  title:
    fontFamily: "Roboto, sans-serif"
    fontSize: "22px"
    fontWeight: 600
    lineHeight: 1.27
  title-small:
    fontFamily: "Roboto, sans-serif"
    fontSize: "16px"
    fontWeight: 600
    lineHeight: 1.5
    letterSpacing: "0.15px"
  body-large:
    fontFamily: "Roboto, sans-serif"
    fontSize: "16px"
    fontWeight: 400
    lineHeight: 1.5
    letterSpacing: "0.5px"
  body:
    fontFamily: "Roboto, sans-serif"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: 1.4
    letterSpacing: "0.25px"
  body-small:
    fontFamily: "Roboto, sans-serif"
    fontSize: "12px"
    fontWeight: 400
    lineHeight: 1.35
    letterSpacing: "0.4px"
  label:
    fontFamily: "Roboto, sans-serif"
    fontSize: "14px"
    fontWeight: 600
    lineHeight: 1.43
    letterSpacing: "0.1px"
  button:
    fontFamily: "Roboto, sans-serif"
    fontSize: "16px"
    fontWeight: 600
    letterSpacing: "0.1px"
rounded:
  hairline-bar: "4px"
  tile: "10px"
  md: "12px"
  fab: "16px"
  sheet: "20px"
  full: "9999px"
spacing:
  xxs: "4px"
  xs: "8px"
  sm: "12px"
  md: "16px"
  gutter: "20px"
  lg: "24px"
  xl: "32px"
components:
  button-primary:
    backgroundColor: "{colors.door-cobalt}"
    textColor: "{colors.on-cobalt}"
    typography: "{typography.button}"
    rounded: "{rounded.md}"
    padding: "0 24px"
    height: "52px"
  button-primary-disabled:
    backgroundColor: "{colors.hairline}"
    textColor: "{colors.iron-muted}"
    rounded: "{rounded.md}"
    height: "52px"
  button-outlined:
    backgroundColor: "{colors.paper}"
    textColor: "{colors.door-cobalt}"
    typography: "{typography.button}"
    rounded: "{rounded.md}"
    padding: "0 24px"
    height: "52px"
  button-text:
    textColor: "{colors.door-cobalt}"
    typography: "{typography.label}"
    height: "48px"
  fab-add-invoice:
    backgroundColor: "{colors.door-cobalt}"
    textColor: "{colors.on-cobalt}"
    typography: "{typography.button}"
    rounded: "{rounded.fab}"
  input:
    backgroundColor: "{colors.paper}"
    textColor: "{colors.black-iron}"
    rounded: "{rounded.md}"
    padding: "16px"
  band:
    backgroundColor: "{colors.door-cobalt}"
    textColor: "{colors.on-cobalt}"
    padding: "16px 20px 20px"
  band-chip:
    textColor: "{colors.on-cobalt}"
    typography: "{typography.label}"
    rounded: "{rounded.full}"
    padding: "0 14px"
    height: "40px"
  band-chip-selected:
    backgroundColor: "{colors.on-cobalt}"
    textColor: "{colors.door-cobalt}"
    typography: "{typography.label}"
    rounded: "{rounded.full}"
    padding: "0 14px"
    height: "40px"
  card:
    backgroundColor: "{colors.paper}"
    rounded: "{rounded.md}"
  invoice-row:
    backgroundColor: "{colors.whitewash}"
    textColor: "{colors.black-iron}"
    typography: "{typography.title-small}"
    padding: "14px 20px"
  icon-tile:
    backgroundColor: "{colors.whitewash-sunk}"
    textColor: "{colors.iron-muted}"
    rounded: "{rounded.tile}"
    size: "44px"
  stud:
    backgroundColor: "{colors.black-iron}"
    rounded: "{rounded.full}"
    size: "8px"
  stud-band:
    backgroundColor: "{colors.black-iron}"
    rounded: "{rounded.full}"
    size: "10px"
  navigation-bar:
    backgroundColor: "{colors.paper}"
    textColor: "{colors.iron-muted}"
    height: "72px"
  bottom-sheet:
    backgroundColor: "{colors.paper}"
    rounded: "{rounded.sheet}"
---

# Design System: Invoice Scanner

## Overview

**Creative North Star: "Bab Sidi Bou"**

The app is a Sidi Bou Said doorway. The paperwork sits on calm whitewash. Cobalt door paint owns the top of every primary screen: the dashboard, invoice details, profile and the sign-in screens all open under a solid cobalt band. That band holds what matters on the screen: the product name, the month's total, the invoice's status and total, or the owner's identity. Below it, everything is flat whitewash and white paper separated by 1dp hairlines. Nothing floats, nothing glows, and there are no gradients or glass.

The signature is the iron stud. A door's row of black iron studs becomes each invoice's progress: three studs for uploaded, read and verified, filled as the invoice moves through the pipeline. The studs end every invoice row, sit inside the details band, label the profile's status breakdown, and follow "Invoice Scanner" on the auth screens as the app's mark. Bougainvillea is the only warm colour. It means "needs you" (to review, couldn't read, rejected, destructive) and nothing else.

Density is calm and one-handed: 20px gutters, generous 52px buttons, and the one next step pinned above the system bar. Every component is standard Material 3. The world supplies palette, type weight, the band and the studs. It does not supply custom controls.

**Key Characteristics:**
- A solid cobalt band opens each primary screen; whitewash below.
- Flat surfaces, 1dp hairlines, 12px radius, no gradients, no glass.
- Three iron studs carry pipeline progress everywhere an invoice's status appears.
- Bougainvillea reserved for "needs you"; verified green for done.
- Amounts in tabular figures, Tunisian format (`1 984,933`, three decimals, comma, thin-space thousands).
- Dark mode is night cobalt, not slate.

## Colors

Whitewash and white paper do the work, one door cobalt owns the top region, black iron carries text and studs, and two signal colours speak only about status.

### Primary
- **Door Cobalt** (door-cobalt): the band at the top of every primary screen, the filled primary button, the FAB, links and focus. It is the same paint in light and dark mode. On cobalt, text is white (on-cobalt) and secondary text is a pale cobalt (on-cobalt-muted).
- **Cobalt Container** (cobalt-container / night-cobalt-container): the selected navigation indicator and selected Material chip.

### Tertiary (signals)
- **Bougainvillea** (bougainvillea, dark: night-bougainvillea): "needs you". Covers To review, Couldn't read, Rejected, the failure ring on a stud, field errors, and destructive actions (Delete invoice, Delete account). Nothing else.
- **Verified Green** (verified-green, dark: night-verified): the Verified stage label only.

### Neutral
- **Whitewash** (whitewash): the page ground under every band.
- **Paper** (paper): cards, inputs, sheets, dialogs, the navigation bar.
- **Sunk Whitewash** (whitewash-sunk): recessed areas such as the 44px file-type tiles, skeleton bars, notes and the document frame.
- **Black Iron** (black-iron): primary text and the filled stud.
- **Iron Muted** (iron-muted): secondary text, dates, section labels, idle icons.
- **Hairline** (hairline): 1dp dividers, card and input borders, disabled button fill.
- **Stud Empty** (stud-empty): a stud the invoice has not reached yet.

### Night (dark scheme)
The dark scheme keeps the door's blue. Night Cobalt (night-cobalt) is the ground, with night-surface for paper, night-sunk for recessed areas, night-ink and night-ink-muted for text, night-hairline for dividers, and night-cobalt-text for links, focus and the primary role. The band stays door-cobalt. In dark mode iron is drawn light (night-ink) on surfaces, so the studs still read as studs against the night ground.

### Named Rules
**The Door Rule.** Cobalt owns the top region of a primary screen as a solid band and is otherwise used only for the primary action, links and focus. It never appears as a tint wash, a gradient, or a card fill.

**The Bougainvillea Rule.** Bougainvillea means "the owner must act". If nothing needs the owner, it is absent from the screen.

**The Iron-on-Cobalt Rule.** Studs drawn inside the cobalt band are black iron (#101820) in both modes; unreached studs there are white at 35% opacity, and a failure is a white ring.

## Typography

**Display Font:** Roboto (the Android system face via Material 3)
**Body Font:** Roboto
**Label/Mono Font:** none distinct; numerals use Roboto with tabular figures

**Character:** One sans family made firm by weight. Headings and labels move to 600; amounts use tight tracking and tabular figures, so columns of millimes line up.

### Hierarchy
- **Display** (600, 36px, -1px tracking, tabular): money only. The month total on the dashboard band and the invoice total on the details band, followed by the currency in Title Small, on-cobalt-muted.
- **Headline** (600, 28px, -0.5px): "Invoice Scanner" on the auth band.
- **Title** (600, 22px): app bar titles and dialog titles.
- **Title Small** (600, 16px): the product name on the dashboard band, vendor names and amounts in rows, section headings ("Details", "Line items · 3"), and stage labels in the band.
- **Body Large** (400, 16px): the greeting, the auth subtitle, and list item labels.
- **Body** (400, 14px, 1.4 line height): hints, notes and dialog content.
- **Body Small** (400, 12px, 1.35, iron-muted): dates and stage in rows, and secondary lines.
- **Label** (600, 14px): chips, text buttons and navigation labels. Buttons use it at 16px.

### Named Rules
**The Tabular Money Rule.** Every amount and count uses tabular figures and `formatAmount`: three decimals, a comma separator, thin-space thousands, and a dash when there is no amount. Never show raw API numbers.

**The Sentence Case Rule.** Labels, section headings and stage names are sentence case in the owner's words ("To review", "Couldn't read"), never the API's words.

## Layout

The layout is a single column on a phone. The horizontal gutter is 20px on app screens and 24px on the auth band. The spacing steps are 4, 8, 12, 16, 20, 24 and 32px. Each primary screen stacks a full-bleed cobalt band (status-bar inset plus 16 to 28px top padding, 20 to 32px bottom), then whitewash content. Invoice rows run edge to edge at 14px vertical padding with a 44px tile, a 16px gap, the text column, and a right-aligned amount above the stud row. Hairline dividers between rows start at the text column, not the screen edge. On invoice details, the one next step (Verify invoice / Export TEIF XML) is a full-width button pinned in a bar above the system bar, with a hairline above it. The list reserves 96px at the bottom for the FAB.

## Elevation & Depth

The system is flat. Depth comes from tone (whitewash ground, paper surfaces, sunk whitewash recesses) and from 1dp hairlines. Cards, app bars, buttons, sheets and dialogs have zero elevation, and the surface tint is turned off. The only lift is the FAB (elevation 2, rising to 4 when pressed), Material's standard cue for the single floating action.

### Named Rules
**The Hairline Rule.** Separate things with a 1dp hairline or a tonal step, never with a shadow.

## Shapes

Corners are gently rounded at 12px for buttons, inputs, cards, notes, the document link and snackbars. Smaller shapes step down: 10px for the 44px file-type tiles and 4px for skeleton bars. Floating and modal shapes step up: 16px for the FAB, and 20px for dialogs and the top of bottom sheets. Chips are full stadiums. Studs are perfect circles: 8px in rows, 10px in the details band, and 7px in the auth mark, spaced at three quarters of their size (5px in the mark).

## Components

### Buttons
Firm and generous, sized for a thumb.
- **Shape:** gently rounded (12px), 52px minimum height, 24px horizontal padding.
- **Primary:** filled door cobalt with white 16px/600 label, no elevation. Legacy ElevatedButtons render identically.
- **Press:** primary controls (FAB, pinned action) are wrapped in `Pressable` and scale to 0.97 (ease-out cubic, 120ms down, 200ms back). The scale is skipped when the system disables animations.
- **Outlined:** paper with a hairline border and cobalt label (night-ink label, outline border in dark).
- **Text:** cobalt label (night-cobalt-text in dark), 48px minimum target.
- **Disabled:** hairline fill, iron-muted label. A busy button swaps its icon for an 18px spinner and its label for a progress phrase ("Verifying…").

### Chips
- **Band chips (dashboard):** filter chips drawn on the cobalt band. They are 40px stadiums with a 14px pad, the label plus a tabular count at 75% opacity. Unselected chips are transparent with an on-cobalt-muted outline at 55%. The selected chip is filled white with a cobalt label. All and To review always show; other filters show only when their count is above zero.
- **Material chips (elsewhere):** paper with a hairline border; when selected, cobalt-container fill and no checkmark.

### Cards / Containers
- **Corner Style:** 12px.
- **Background:** paper.
- **Shadow Strategy:** none (see Elevation & Depth).
- **Border:** 1dp hairline.
- **Internal Padding:** 16px; list-style rows inside cards keep their own row padding and are divided by hairlines.
- **Notes:** sunk whitewash, 16px padding, 12px corners, no border; bougainvillea text when alerting.

### Inputs / Fields
- **Style:** filled paper, 1dp hairline outline (night-outline in dark), 12px corners, 16px padding, iron-muted labels and icons.
- **Focus:** the outline goes to 2dp cobalt (night-cobalt-text in dark).
- **Error:** bougainvillea outline (2dp when focused) and bougainvillea error text.

### Navigation
- **Bottom bar:** Material 3 NavigationBar on paper, 72px tall, with two destinations (Invoices, Profile). The selected destination has a cobalt-container pill, a filled icon and a 600 label. Idle icons are iron-muted.
- **App bar:** whitewash ground, no elevation, left-aligned Title. On invoice details it takes the cobalt band colour so the bar and band read as one door.
- **FAB:** extended "Add invoice" in door cobalt with 16px corners. It opens a bottom sheet of three options: camera, photo and file.

### Bottom Sheets and Dialogs
Paper, no tint, 20px corners, with a drag handle in the outline colour. Dialog content is Body in iron-muted. Snackbars float, use 12px corners, and invert to black iron (night-ink in dark).

### Stud Row (signature)
Three circles: uploaded, read, verified. A reached stud is solid iron. While the document is queued or being read, the next stud breathes between 20% and 90% opacity (1100ms, ease-in-out); with reduced motion it rests at half. On failure or rejection the read stud is a 1.5px bougainvillea ring. Unreached studs are stud-empty. State changes animate over 220ms (ease-out cubic). The row exposes one semantic label, "Progress: <stage>". It never appears without the stage label nearby in words.

### Cobalt Band (signature)
A full-bleed door-cobalt block at the top of each primary screen, with light status-bar icons. Dashboard: "Invoice Scanner" in Title Small, 24px gap, greeting, Display total + currency, count line, band chips. Details: band stud row (10px) + stage label, stage hint, Display total, "including TVA" line, upload date. Profile: avatar and name. Auth: Headline "Invoice Scanner" followed inline by the three-stud mark (third stud at 45%), then a Body Large subtitle naming what the screen does.

### Document Link
A row directly under the details band: paper, hairline, 12px corners, 16 by 14px padding. It holds a file-type icon in cobalt text colour, "Original document", the filename in Body Small, and a chevron. It opens the document full screen.

## Do's and Don'ts

### Do:
- **Do** open every primary screen with a solid door-cobalt band that holds that screen's most important fact.
- **Do** show an invoice's status as the three-stud row plus its owner-language stage label from `InvoiceStage`.
- **Do** read colours through `AppPalette.of(context)` so light and night cobalt both resolve; use bougainvillea only via `stage.color` or for errors and destructive actions.
- **Do** format every amount with `formatAmount` and tabular figures, with the currency in a quieter style after it.
- **Do** keep components standard Material 3 and keep surfaces flat: 1dp hairlines, 12px corners, zero elevation.
- **Do** pin the one next step full-width above the system bar and wrap primary controls in `Pressable`.

### Don't:
- **Don't** use bougainvillea for decoration, branding or emphasis; it only means "needs you".
- **Don't** add gradients, glass, blur, or drop shadows to cards and containers.
- **Don't** use pastel status pills or a white card grid with one blue accent; status lives in the studs and the coloured stage word.
- **Don't** let dark mode drift to grey or slate; its ground is night cobalt.
- **Don't** show raw exception text or API status words; use plain recovery copy.
- **Don't** reach for `AppColors` in new code; it holds light-only legacy values.

### Future direction (not shipped)
The following are open ideas, not rules: a display face for totals; an authored motion where the third stud fills on Verify; and door geometry or ornament in the band.
