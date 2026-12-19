# Reference study — V2.17.1

Reviewed seven screenshots and sampled visual frames spanning each of three attached screen recordings (no audio transcript requested). The screenshots and recordings illustrate other apps; they are design references only, not copied interface assets.

| Reference | Observations | LifeLedger implementation |
|---|---|---|
| Finance screenshots: sidebar | Group related functionality; compact labels and clear iconography | Finance studio with three focused sections, existing Plan/You retain original tools |
| Finance screenshots: statement | Date presets, selectable period, preview, transaction count and totals, explicit export | Current month, FY to date, last 3/6 calendar months, custom date, account + search filters, filtered CSV |
| Finance screenshots: settings | Appearance, privacy, biometric and data controls separated | Existing global Appearance and lock preserved; temporary amount mask within Finance Studio |
| Finance screenshots: category templates and icon chooser | Recognition through consistent icons, user-defined categories | A distinct Material icon library, per-category icon preference, add custom category |
| Finance screenshots: accounts | Summarised balances; separate account rows | Positive/negative/net balances and drill into filtered statements |
| 6311.mp4 (10.5s) | Blue translucent desktop dashboard, morning/afternoon/evening tasks, habits, goal progress, energy and life balance charts | Compact real daily progress, goals and habits on Today; preserve existing adaptive planning |
| 6313.mp4 (30.1s) | Soft visual greeting, colourful habit tiles, water logging, mood check-in, library and goals | Existing Moments/Horizon/Scholar preserved; structured wellness controls inside Selene, no decorative extra dashboards |
| 6315.mp4 (24.9s) | Phone planner, energy slider, habit progress, yearly goals and progress rings; sync message | Mobile-first compact progress and navigation; no new cross-device sync promise |

## Web references and design decisions

- Apple Human Interface Guidelines, Materials (https://developer.apple.com/design/human-interface-guidelines/materials): use materials to establish hierarchy rather than blur every element. Shared Atlas glass plus one clipped Selene summary blur; rose gradient panels elsewhere. Original LifeLedger appearance, not an exact Apple interface.
- Apple Human Interface Guidelines, Layout (https://developer.apple.com/design/human-interface-guidelines/layout): consistent spacing, readable hierarchy, useful compact controls. Single dominant next-period estimate, split views instead of long scrolling dashboard.
- Android accessibility foundations (https://developer.android.com/design/ui/mobile/guides/foundations/accessibility): contrast, accessible controls and touch targets. Semantic calendar labels, high-contrast glass fallback, standard Material input controls; testing on actual display and large text remains necessary.
- Apple Cycle Tracking (https://support.apple.com/en-us/120356): prediction informed by logged history; never present predictions as contraception or diagnosis. LifeLedger uses its own transparent recency-weighted date estimator, not Apple's algorithm.
- NHS irregular periods (https://www.nhs.uk/symptoms/irregular-periods/): real cycle lengths can vary and a change in usual pattern can require medical advice. Forecast shows history-derived range, with no certainty or fertility inference.

## Forecast method

1. Filter period starts not after today; sort chronologically.
2. Calculate observed days between consecutive logged starts.
3. Keep the latest six intervals, with linear weights 1,2,…,n (recent dates have greater weight).
4. Round the weighted average to a whole calendar day and add it to the last recorded start.
5. Show the wider of the recent observed min/max and a ±2-day interval (minimum interval 1 day). This is **not** a probabilistic confidence interval.
6. If past its window, display the old estimate and invite new records. Never auto-create a period, assume a missed cycle, predict pregnancy, or generate a fertility date. More data does not guarantee accuracy.

Remaining ideas from references for separate validated development: illustrated planner backgrounds, water/energy dashboard cards, PDF statements, category icon integration across every page, and real desktop parity/sync. Existing functionality is not represented as newly completed.
