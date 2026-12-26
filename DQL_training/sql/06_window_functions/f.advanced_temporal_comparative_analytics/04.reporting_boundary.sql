/*
Drill 04: Reporting-period boundary investigation

Business scenario
The commercial analytics department is preparing its June 2026 revenue report.

A previous implementation used date boundaries that excluded some transactions
ccurring late on the final day of the month.

The department wants the reporting logic corrected.
Part A — Reproduce the reporting problem
Produce June revenue using an inclusive BETWEEN filter with June 1 and June 30
as its boundaries.

Part B — Correct the reporting problem
Produce the same report using a half-open temporal interval.

Part C — Investigate the discrepancy
Identify every transaction included in the corrected report but excluded from the original report.
*/
        select * from raw.customer_transactions;

        select
            min(transaction_at) as earliest,
            max(transaction_at) as latest
        from raw.customer_transactions

with between_tbl as (
    select
        transaction_id,
        transaction_at,
        revenue
    from raw.customer_transactions
    where transaction_at between
        '2026-06-01' and '2026-06-30'
),
tmp_interval_tbl as (
    select
        transaction_id,
        transaction_at,
        revenue
    from raw.customer_transactions
    where transaction_at >= '2026-06-01'
        and transaction_at < '2026-06-30'
),
between_tbl_validation as (
    select
        count(transaction_id) as btn_txn_count,
        sum(revenue) as btn_tot_revenue
    from between_tbl
),
interval_tbl_validation as (
    select
        count(transaction_id) as int_txn_count,
        sum(revenue) as int_tot_revenue
    from tmp_interval_tbl
),
joined_audit_tbl as (
    select
        btn_txn_count,
        btn_tot_revenue,
        int_txn_count,
        int_tot_revenue
    from between_tbl_validation
    cross join interval_tbl_validation
)
select
    btn_txn_count,
    int_txn_count,
    btn_txn_count - int_txn_count as missing_txn_count,
    btn_tot_revenue,
    int_tot_revenue,
    btn_tot_revenue - int_tot_revenue as revenue_difference
from joined_audit_tbl

--Extending the upper boundary extends the date to the first date / hours
--of the first date of the next month
