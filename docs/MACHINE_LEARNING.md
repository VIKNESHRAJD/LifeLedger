# Local intelligence

LifeLedger uses recorded history for reports, planning and recommendations. Many features are deterministic rules or statistical summaries. A generative language model is not included in the reviewed source.

## Baseline through 2.27.0

| Module | Method |
| --- | --- |
| Financial Outlook | Historical monthly averages, ranges, pace and rolling-origin error |
| Meridian | Median spending estimates, recurring candidate review and budget rollover |
| Rhythm | Heuristic ranking using time, weekday, recency, duration and feedback |
| ORACLE | Historical focus capacity and conflict-aware seven-day schedule proposals |
| Aura / Signal | Deterministic local queries and structured replies |
| Synapse | Deadline and keyword-based next-step recommendations |
| Selene | Historical cycle estimates and observed variation |

These methods need enough recorded data. Missing records do not establish that an activity or expenditure did not happen. Cycle estimates are not diagnosis or contraceptive advice.

## CORTEX (2.31.0 development package)

CORTEX adds small regression models written in Dart. It uses the device's existing records and runs computation in an isolate. Model weights are retained in memory.

| Task | Algorithm and training data |
| --- | --- |
| Focus completion | Logistic regression on completed versus postponed sessions, using scheduled hour, weekday, weekend and duration |
| Actual focus duration | Ridge regression among completed sessions |
| Habit completion | Logistic regression using prior daily check-in history |
| Weekly spending | Exponential smoothing (alpha 0.45), compared with an expanding average |
| Unusual spending | Category median and median absolute deviation |

The regression datasets require at least 24 observations and the classification fit requires both outcomes with at least four examples each in the training subset. The last quarter is held out for comparison with an earlier-mean baseline, using Brier score or mean absolute error. Models that fail to improve on the baseline are not presented as useful forecasts. Improving models may then be fitted on the eligible history.

Focus uses at most 300 resolved past outcomes. Habit data uses up to 84 prior calendar days; missing check-ins count as zero. Spending uses eight consecutive seven-day totals ending yesterday, with minimum activity requirements and a recent backtest. Unusual spending flags are prompts to review, not proof of misuse. The focus-start heatmap counts activity, not measured productivity.

Open Library → CORTEX once the development package has been installed. Refresh after editing records. Schedule suggestions require user review in CHRONOS.

There is no measured generalisation performance across independent users. Small backtests and incomplete personal logs limit predictive usefulness. The development package's tests and current runtime behaviour need to be validated before release.

## Future work

Optional local language inference and permission-aware retrieval are planned. Any assistant should cite its source records, avoid accessing locked content without authorization, and require approval for changes.
