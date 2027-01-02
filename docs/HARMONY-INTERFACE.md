# Harmony — 2.38.0+55 interface refinement

This release is inspired by contemporary media-app hierarchy, not a copy of an Apple interface. LifeLedger's own brand, user-selected palettes, saved settings, financial colours, and original modules remain.

## Layout audit

| Surface | Problem in 2.37 | Harmony change |
| --- | --- | --- |
| Home | Unrelated standalone tile and cards, inconsistent margins | Existing personalised greeting and Academia shortcut retained, grouped voice and money actions, aligned quick actions |
| Money | Search and three feature icons shared the small toolbar; amount and popup occupied the same trailing area | Single global search, labelled accounts/reports route, real monthly totals, transaction amounts stack when narrow |
| Library | Uneven independent cards, Academia accessible only through Home | Uniform grouped module rows on phones, aligned two-column cards on wider layouts, direct Academia access |
| Plan | Transport, subscriptions and organiser used different row styles | One travel and services group; existing planner modules and budget fold retained; fold subtitle visible |
| You | Profiles below tools, nested security expansion, duplicate report action | Profile-first groups, preferences, services, privacy, backup, information; individual export formats inside one destination |
| Finder | Different icon, text and arrow alignment | Same responsive menu row, existing searchable module metadata and protected routing retained |
| Finance Studio | Wide content and unrestricted trailing amounts | Bounded content, responsive account and statement value rows, masked strings retained |
| Transport | Wide grid could ignore large system text; action cells could have uneven heights | Effective-width grid, equal-height rows, clipped glass corners, original transport palette and editor behaviour |
| Voice | Standalone control card | Consistent recording header and transcript heading; all TinyASR operations, warnings and callbacks retained |
| Profile, personalisation, private account editors | Very wide forms on larger screens | Shared centred content bounds without changing inputs or save/authentication logic |

## Design rules

- Full-width grouped surfaces on phones, 840 logical-pixel maximum for the main content column.
- 16/24 logical-pixel gutters, 40-pixel icon wells, 64-pixel minimum menu row, 24-pixel inter-section spacing.
- Rows grow with text instead of clipping. Large text and narrow devices use a stacked ledger amount layout and adapt navigation labels.
- Existing Nocturne/Atlas/Prism colours and glass settings supply the surfaces. High contrast uses solid group panels; no extra per-row live blur.
- The same five tab destinations, brand tap and Android Back behaviour are retained. Tamil group labels are included; detailed screens can still contain English text.

## Reachability and preservation

You includes both existing profile editors, Appearance, Personalisation, Voice Intelligence, Selene, private accounts, subscriptions, receipts, all three export choices, device authentication and Lock now, Privacy checks, recovery/reminders, Drive, encrypted backup, confirmed restore, Continuum device exchange, automation and About. The old duplicate full-ledger Excel callback is represented once in Exports & reports. Money tools retains private accounts, Finance Studio, Reports and receipts. Nothing is automatically exported, recorded, unlocked, restored or posted.

The SQLite schema, financial calculations, native TinyASR bridge and model hashes, Android manifest, production signing configuration and dependency lockfile are not changed. This is an interface/navigation change, not a redesign of every individual module editor. Older specialized pages retain their own layouts where not addressed above.

## Acceptance

New widget tests target narrow, normal and wide layouts, large text, tap/disabled behaviour, aligned module tiles, long financial values, all five destinations, menu reachability, export choices and denied device authentication. Run the entire Flutter suite on the target SDK. Physical UAT cases UI-38-01 through UI-38-05 supplement all prior catalog cases, including Voice 37 cases. Test both physical Android devices and all retained security/backup behaviours using fictional records. Automated tests alone do not demonstrate real-device visual quality or recognition performance.
