/*
Drill 06: Temporal grain and duplicate investigation

Business scenario
The data warehouse team intends to use monthly supplier evaluations and daily
inventory snapshots in downstream analytical reports.

However, the team suspects that some source observations may have been corrected and
resubmitted.

The raw system retains both versions.
Part A — Supplier temporal grain
Investigate whether the supplier performance dataset satisfies its intended business
grain.

Identify every supplier-month combination that has multiple records.

Produce a summary containing the affected entity, reporting month, record count,
earliest recording timestamp and latest recording timestamp.
Part B — Inventory temporal grain
Perform an equivalent investigation on the inventory snapshot dataset.

Remember that inventory is warehouse-specific.
Part C — Version resolution
The business has approved the following resolution policy for both datasets:
When multiple observations exist at the same business grain, the most recently
recorded observation is authoritative. If recording timestamps are identical, the
highest record identifier is authoritative.

Produce a cleaned analytical result for each dataset without deleting or modifying
source records.
*/

--PART A
create temp table monthly_supplier_report as
with base_tbl as (
    select * from raw.supplier_monthly_performance
),
tbl_grain as (
    select
        record_id,
        count(*) as row_count
    from base_tbl
    group by record_id
    having count(*) > 1
),
monthly_supplier_tbl as (
    select
        supplier_id,
        reporting_month,
        count(*) as record_count
    from base_tbl
    group by supplier_id,
            reporting_month
),
duplicate_supp_combos as (
    select
        supplier_id,
        reporting_month,
        record_count
    from monthly_supplier_tbl
    where record_count > 1
),
first_last_calc as (
    select
        supplier_id,
        reporting_month,
        record_count,
        first_value(reporting_month) over (partition by supplier_id order by
            reporting_month) as earliest_recording,
        last_value(reporting_month) over (partition by supplier_id order by
            reporting_month rows between unbounded preceding and
                unbounded following) as latest_recording
    from monthly_supplier_tbl
)
select * from first_last_calc;

select * from monthly_supplier_report
where record_count = 1;


--PART B
create temp table monthly_warehouse_report as
with base_tbl as (
    select
        snapshot_id,
        product_id,
        warehouse_city,
        snapshot_date,
        recorded_at,
        first_value(snapshot_date) over (partition by product_id, warehouse_city order by
            snapshot_date, recorded_at) as earliest_recording,
        last_value(snapshot_date) over (partition by product_id, warehouse_city order by
            snapshot_date, recorded_at rows between unbounded preceding and
                unbounded following) as latest_recording
    from raw.inventory_daily_snapshots
),
tbl_grain as (
    select
        snapshot_id,
        count(*) as row_count
    from base_tbl
    group by snapshot_id
    having count (*) > 1
),
monthly_wh_tbl as (
    select
        product_id,
        warehouse_city,
        snapshot_date,
        earliest_recording,
        latest_recording,
        count(*) as record_count
    from base_tbl
    group by product_id,
            warehouse_city,
            snapshot_date,
            earliest_recording,
            latest_recording
),
duplicate_wh_combos as (
    select
        product_id,
        warehouse_city,
        snapshot_date,
        record_count
    from monthly_wh_tbl
    where record_count > 1
),
wh_monthly_report as (
    select
        product_id,
        warehouse_city,
        record_count,
        snapshot_date,
        earliest_recording,
        latest_recording
    from monthly_wh_tbl
)
select * from wh_monthly_report
    ;

select * from monthly_warehouse_report
where record_count = 1;

--PART C
--supplier_monthly_validation
with report_count as (
    select
        count(*) as unique_records,
        count(distinct supplier_id) as rpt_supplier_count
    from monthly_supplier_report
    where record_count = 1
),
duplicate_excess_records as (
    select
        count(*) as duplicate_records,
        count(distinct supplier_id) as dup_supplier_count
    from monthly_supplier_report
    where record_count > 1
),
raw_records_count as (
    select
        count(*) as raw_tot_rows,
        count(distinct supplier_id) as raw_supplier_count
    from raw.supplier_monthly_performance
)
select
    unique_records,
    rpt_supplier_count,
    duplicate_records,
    dup_supplier_count,
    raw_tot_rows,
    raw_supplier_count
from raw_records_count
cross join report_count
cross join duplicate_excess_records
    ;

--I do not understand why we need to assesse the raw records against the
--report records, the two tables have different grains thus the row count will
--always differ, help me understand the validation criteria. That is the reason
--i have not done the second validation as i was not sure if what i have done
--in the CTE above is correct
