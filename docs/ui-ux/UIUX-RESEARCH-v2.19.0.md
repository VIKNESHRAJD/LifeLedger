# LUMEN — UI/UX research and implementation notes

## Research-to-implementation decisions

| Research reference | Design decision in LifeLedger |
|---|---|
| Apple Human Interface Guidelines — Tab bars (https://developer.apple.com/design/human-interface-guidelines/tab-bars) | Keep the existing five stable top-level destinations. Search is a toolbar action, not a sixth destination. |
| Apple HIG — Materials (https://developer.apple.com/design/human-interface-guidelines/materials) | Use the live backdrop effect for the main toolbar and dock. Existing content panes retain tinted translucent gradients without a live blur by default. This is a Flutter implementation inspired by materials guidance, not Apple's native implementation. |
| Apple HIG — Toolbars (https://developer.apple.com/design/human-interface-guidelines/toolbars) | Place a feature search in the toolbar accessible from every main destination. Keep existing Money actions, and allow the brand title to ellipsize when room is limited. |
| Android — Layouts and navigation patterns (https://developer.android.com/design/ui/mobile/guides/layout-and-content/layout-and-nav-patterns) | Keep major destinations predictable, group related tasks and tools, do not hide the existing add-entry action. |
| Android — Accessibility (https://developer.android.com/design/ui/mobile/guides/foundations/accessibility) | Use descriptive labels, explicit text for overdue status, standard tappable controls and semantic progress labels. Do not rely solely on colour. Larger text uses one-column layouts. This is design intent, not an accessibility certification. |
| Flutter — General approach to adaptive apps (https://docs.flutter.dev/ui/adaptive-responsive/general) | Branch content layouts using actual available width and text scale rather than device type. Two columns for wide modules and the daily dashboard; single-column on compact widths and large text. |
| Flutter — Performance best practices (https://docs.flutter.dev/perf/best-practices) | Lazy finder results, inexpensive static loading state, avoid applying backdrop blur to all card content. No benchmark or frame-rate claim until device profiling. |

## Navigation and data

The finder searches a fixed catalog of 12 feature labels, descriptions and aliases such as "expenses", "notes", "habits" and "period". It does not index stored records or open a network connection. Opening a search result navigates to the existing feature, never simulates an action. Selene remains opt-in and its records remain encrypted locally.

The redesigned Today agenda shows saved open organiser records due on or before today and honors the existing show-reminders preference. Agenda rows open the actual Organiser. Daily progress uses saved tasks, Horizon check-ins and goal percentages. Goals and habits can be refreshed. No invented sample values are displayed.

Finance bars show a share of total recorded income plus recorded expenses within the existing filtered statement, not a budget limit or investment recommendation. When privacy is enabled, both the monetary totals and bar lengths disappear. Transaction counts remain visible. Export remains the existing explicit CSV action.

## Design verification to run on your phone

- Portrait 320–430 logical pixels, landscape and tablet window; no clipping, horizontal scroll or unreachable buttons.
- System large fonts and high contrast; inspect all five tabs, search and long module descriptions.
- Both black and light global modes, several colour palettes, glass on/off, Selene dark/light rose.
- Search for notes, expenses, habits, period, case-insensitive queries and no matches; verify result routes.
- Empty and populated ledger; completed and overdue tasks; verify agenda and progress are truthful.
- Finance filter and amount hiding: no proportional bar when hidden, export unavailable while hidden.
- Scroll performance in Flutter profile mode on actual Android hardware; compare frame timings versus prior build.
- Confirm existing Google Drive, lock, reminder and Selene behaviour using a test profile; no changes made to their storage or native services.
