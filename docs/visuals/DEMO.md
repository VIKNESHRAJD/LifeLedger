# Application demonstration

Use a separate Android emulator or spare test device, not a daily-use installation. Install the exact build being documented. Do not connect a personal Google account, import personal backups, enable notification previews or use real contacts, health records or payment details.

## Record a short walkthrough

| Screen | Demonstration | Suggested output |
| --- | --- | --- |
| Today | Open the dashboard in light mode | today.png |
| Money | Record fictional income and expenses | money.png |
| Reports | Show category totals for the fictional records | reports.png |
| Plan | Add a task and mark it complete | plan.png |
| Scholar | Create and open a study note | notes.png |
| Academia | Add a subject and exam (if available) | academia.png |
| Appearance | Show the same dashboard in dark mode | dark.png |
| Selene | Optional: show a fictional cycle calendar; omit if sensitive or unavailable | selene.png |

Use these fictional records in the same month and account:

- Income: 10,000 INR; laboratory stipend (fictional).
- Expenses: 1,200 INR groceries, 350 INR transport, 450 INR books.
- Expected sum of expenses: 2,000 INR. Net income less expenses: 8,000 INR. Starting balance assumed zero.
- Optional transfer of 500 INR to another test account: overall income, expense and net must remain unchanged.
- Note: "Linear algebra revision"; task: "Review eigenvalues"; subject: Statistics.
- Optional Selene: manually enter fictional history; never use a real person's reproductive data.

Do not manufacture unsupported screens. Record missing features and failed checks separately.

## Capture and review

1. Run `adb devices -l` and choose the isolated test device explicitly.
2. Navigate to the screen in the app. From the repository:

```bash
python3 scripts/capture_demo.py --serial emulator-5554 --output "$HOME/LifeLedger-demo-review" --name today
```

Replace the example serial with the actual test device serial. Repeat using the names in the table. If Android blocks capture, do not bypass the protection; omit that screen.

3. Review every image at full size, including status bars, account names, dates, notification banners, recent files, URLs and keyboard suggestions. Discard anything that is not safe to publish.
4. Write the tested application version, device model, Android version and capture date in your gallery description. Use `adb -s SERIAL shell getprop ro.build.version.release` and the app's About page (when present). Do not publish the device serial.
5. Manually copy approved PNGs into `docs/visuals/screenshots/`. Use [gallery template](GALLERY-TEMPLATE.md) to make a gallery only for images that actually exist. Do not add empty placeholders.
6. Optionally record a short clip with Android's screen recorder, with microphone and notification previews off. Review the full video and audio before sharing; never upload raw recordings automatically.

For dark mode and larger text, capture the same task rather than comparing unrelated screens. Keep screenshots unaltered except for privacy redaction or cropping outside the app; describe any redaction. The social preview is a brand graphic, not an application screenshot.
