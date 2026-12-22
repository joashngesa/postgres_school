| Engineering requirement | SQL technique |
|---|---|
| Calendar day difference | `date2 - date1` |
| Event duration | `timestamp2 - timestamp1` |
| Total duration in hours | `extract(epoch from duration) / 3600` |
| Future deadline | `event_date + interval` |
| Historical cutoff | `event_date - interval` |
| Monthly normalization | `date_trunc('month', date)` |
| Customized time bucket | `date_bin()` |
| Continuous calendar | `generate_series()` |
| Expected entity-period combinations | `CROSS JOIN` |
| Missing observations | Calendar scaffold + `LEFT JOIN` |
| Previous observation | `LAG()` |
| Next observation | `LEAD()` |
| Initial baseline | `FIRST_VALUE()` |
| Latest historical value | `LAST_VALUE()` with appropriate frame |
| Previous calendar period | Temporal self-join or complete calendar |
| Percentage growth | Difference divided by baseline |
| Safe division | `NULLIF()` |
| Rolling observations | `ROWS BETWEEN ...` |
| Rolling time interval | `RANGE BETWEEN ...` |
| Cumulative performance | `UNBOUNDED PRECEDING` |
| Complete window validation | Windowed `COUNT()` |
| Reusable window definition | `WINDOW` clause |
| Weighted rolling ratio | Windowed numerator and denominator sums |
| Missing-period detection | `LAG()` + date arithmetic |
| Consecutive dates | Date − `ROW_NUMBER()` |
| State transition detection | `LAG()` + `CASE` |
| Null-safe change detection | `IS DISTINCT FROM` |
| Episode identification | Cumulative `SUM()` of transition flags |
| Historical validity | Effective-date join |
| Latest known historical record | `LATERAL` + ordered `LIMIT 1` |
| Lead-time distribution | `PERCENTILE_CONT()` |
| Reproducible investigation | Explicit `as_of_date` |
| Historical leakage prevention | Event and availability cutoffs |
