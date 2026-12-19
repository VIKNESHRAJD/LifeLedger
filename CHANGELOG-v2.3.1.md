# LifeLedger V2.3.1 — Nocturne

- New independent light/dark surface and semantic colour system; default Field Notes palette ID retained with new Nocturne appearance.
- Dark graphite canvas, elevated slate panels, violet navigation, teal income, coral expenses, amber planning and blue receipts.
- Home dashboard hierarchy: cash flow first, workspace shortcuts, then reminders and existing spending/recent-entry preferences. Direct access to Reporting Studio.
- Redesigned app bar, month selector, navigation, summary, entry tiles, forms, cards and sheets.
- Theme-aware report metrics, flow chart and heatmap; dynamically chosen black/white heatmap labels. Assistant and forecast metric cards also adapt.
- Short recoloured Signature Reveal; native navigation defaults retained; reduced-motion-aware navigation indicator; cached theme instances. Existing lazy ledger and export optimisations retained.
- Corrects report-engine interpolation lint where present.
- Adds 8 Dart tests. No database migration, dependency upgrade, native Android changes or signing changes. Existing ProGuard fix remains untouched.
- Verification: patch/reapply against reconstructed V2.3.0, contrast calculations and package integrity; full Flutter/device validation required. Some older explicit colour panels remain.

### Installer correction
- Accept multiline chart/metric argument lists and trailing commas.
- Replace legacy chart legends without introducing nonconstant values into const widgets.
- Require both report metric calls to match before writing.
