# User acceptance testing

Use a test profile and disposable data. Do not ask testers for bank statements, real diary content, health history, credentials or system logs containing personal information. Participation is voluntary.

Record build version, device model, OS, scenario, expected result, actual result, pass/fail/blocked, and a redacted reproduction description. Every scenario below starts as **not run**.

| ID | Task | Expected outcome |
| --- | --- | --- |
| U01 | Fresh installation; open dashboard | No crash or sample financial entries presented as real |
| U02 | Add fictional income and three expenses from the demo guide | Expense total 2,000 INR, net 8,000 INR |
| U03 | Transfer 500 INR between two test accounts | Account balances change; aggregate income and expense do not |
| U04 | Create a category and set a monthly budget | Category can be reused; budget appears in the intended month |
| U05 | Close and reopen app | Saved records are retained |
| U06 | Add task, complete it, reopen app | Completion state persists |
| U07 | Create and search for a note | Note can be found and edited |
| U08 | Save fictional diary or protected note and try incorrect unlock | Protected content is not revealed |
| U09 | Change appearance and restart | Preference persists; contrast and alignment remain usable |
| U10 | Set large system text, inspect narrow screen and reduced motion | Text and controls remain accessible; report overflow or unwanted motion |
| U11 | Export encrypted archive and restore into disposable test installation | Supported records restored; wrong passphrase rejected without overwriting data |
| U12 | Open supported cycle tracking with fictional entries | Recorded dates and estimates distinguishable; no medical guarantee |
| U13 | Disconnect network and use local finance and notes | Local work remains available; network actions fail clearly |
| U14 | Open academic workspace and review exam countdown | Correct date and protected workspace behavior |
| U15 | Navigate to About (where implemented) | Version matches installed build; no contradictory version labels |

Mark features not present in the tested build as blocked/not applicable with a reason. Do not infer success from a screenshot. Record each failure with expected/actual results, and rerun after the fix. Do not publish tester names without permission.

## Release gate

Fix crashes, incorrect balances, record loss and unauthorized data exposure before wider distribution. Review accessibility, layout and onboarding defects. Publish only actual test results, with device coverage and known limitations; no evidence is available yet from this phase.

Use a private report for suspected vulnerabilities as described in SECURITY.md.
