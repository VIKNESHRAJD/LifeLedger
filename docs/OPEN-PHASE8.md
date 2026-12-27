# Accessibility and demonstration

This maintenance phase changes the main navigation, dashboard labels, heading semantics, quick-action layout and the OS high-contrast theme. It does not change database schema, forecasts, notification behavior, production screenshot protection, version or signing.

## Accessibility changes

- Navigation labels use the existing English/Tamil preference. The selected label remains visible when screen width or text scale constrains the dock.
- The dashboard's quick actions stack when space is insufficient. Existing motion settings remain in effect.
- The main section title is a semantic heading. The system high-contrast setting selects an opaque card and input theme without saving a new palette or glass preference.
- The translation additions cover the main navigation, selected dashboard labels, report shortcuts and headings. Other screens, dates and system controls may still be English. Tamil wording needs native-reader review.

Design references: [Flutter accessibility](https://docs.flutter.dev/ui/accessibility), [accessibility testing](https://docs.flutter.dev/ui/accessibility/accessibility-testing), [UI design and styling](https://docs.flutter.dev/ui/accessibility/ui-design-and-styling).

## Screenshot workflow

The production activity sets FLAG_SECURE. Do not remove that protection from the normal app. Instead prepare a separate local debug source copy using scripts/prepare_demo.py. Its package ID is com.vikneshraj.vikneshrajd.demo and its app label is LifeLedger Demo. Android assigns the demo its own app-private storage. It uses the actual LifeLedger screens, not fabricated UI.

The copied activity skips FLAG_SECURE only when the demo application ID and the Android debuggable flag both match. Other IDs and release builds remain protected. The production source is never modified by this tool. Do not commit the demo copy or use it as a release build.

A debug manifest overlay removes INTERNET; inspect the final APK before installing. Offline demo screens use real local repositories. Do not log in, import files, restore backups, grant unnecessary permissions or add real records. This build is intended exclusively for a fresh disposable Android emulator without personal accounts or files. It is **not** a secure production sandbox: local import controls still exist and all demo screens may be captured. Native module behavior and the screenshot result require device verification.

## Fictional records

Create a Cash account with zero opening balance. Enter all the following in the current month:

| Entry | Type | Amount INR | Category |
| --- | --- | ---: | --- |
| Sample stipend | Income | 10000 | Salary |
| Groceries | Expense | 1200 | Food |
| Bus pass | Expense | 350 | Transport |
| Study books | Expense | 450 | Education |

Expected income: 10,000 INR; expenses: 2,000 INR; net: 8,000 INR. Add a fictional task, subject and study note manually. For Selene, select a suitable fictional test profile and enter invented cycle history; estimates are not medical guidance. Never enter real diary or health data.

After capture, review status bars, dates, notifications, and the entire image. Mark the gallery as demo data from a separate build, and give its actual version. Only reviewed screenshots belong in Git.

## Verification checklist

| Check | Expected |
| --- | --- |
| Standard Android build screenshot | Remains blocked by existing policy |
| Demo APK validation | Distinct ID, debug flag, no INTERNET |
| Fresh emulator install | Separate app label; no production records |
| Demo screenshot | Genuine app screen captured |
| Large text | No clipped primary actions, horizontal overflow or inaccessible labels |
| TalkBack | Navigation and primary actions are described |
| Light/dark and high contrast | Content is readable; high contrast uses opaque cards |
| Reduced motion | Existing preference respected |
| Language switch | Main navigation labels change; user-entered text stays intact |
| Finance | Fictional totals match the table |

Run the Flutter suite and inspect these behaviors on the actual Android device or emulator. Automated tests in this package are not a claim of full WCAG compliance. Record actual outcomes, build version and device details.

References: [Android application IDs](https://developer.android.com/build/configure-app-module), [APK Analyzer](https://developer.android.com/tools/apkanalyzer).
