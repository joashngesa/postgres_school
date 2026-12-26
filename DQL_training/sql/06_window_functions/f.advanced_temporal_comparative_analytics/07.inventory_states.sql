
--Drill 07: Inventory state investigation
select  * from raw.inventory_daily_snapshots
--create temp table monthly_warehouse_report as
with base_tbl as (
    select
        snapshot_id,
        product_id,
        warehouse_city,
        snapshot_date,
        recorded_at,
        first_value(snapshot_date) over (partition by product_id, warehouse_city order by
            snapshot_date, snapshot_id) as earliest_recording,
        last_value(snapshot_date) over (partition by product_id, warehouse_city order by
            snapshot_date, snapshot_id rows between unbounded preceding and
                unbounded following) as latest_recording,
        available_units,
        first_value(available_units) over (partition by product_id, warehouse_city
            order by snapshot_date, snapshot_id) as opening_inventory,
        last_value(available_units) over (partition by product_id, warehouse_city
            order by snapshot_date, snapshot_id rows between unbounded
                preceding and unbounded following) as closing_inventory,
        count(snapshot_date::date) over (
            partition by product_id, warehouse_city) as recorded_days,
        count(snapshot_date::date) filter (
            where available_units is not null) over (
                partition by product_id, warehouse_city
            ) as known_days,
        count(snapshot_date::date) filter (
            where available_units is null) over (
                partition by product_id, warehouse_city
            ) as unknown_days,
        count(snapshot_date::date) filter (
            where available_units = 0) over (
                partition by product_id, warehouse_city
            ) as stockout_days
    from raw.inventory_daily_snapshots
    where snapshot_date >= '2026-06-01' and
        snapshot_date <= '2026-06-06'
),
product_wh_metrics as (
    select
        product_id,
        warehouse_city,
        earliest_recording,
        latest_recording,
        opening_inventory,
        closing_inventory,
        recorded_days,
        known_days,
        unknown_days,
        stockout_days,
        min(available_units) as min_inventory,
        max(available_units) as max_inventory,
        avg(available_units) as avg_inventory
    from base_tbl
    group by product_id,
            warehouse_city,
            earliest_recording,
            latest_recording,
            opening_inventory,
            closing_inventory,
            recorded_days,
            known_days,
            unknown_days,
            stockout_days
)
select
    product_id,
    warehouse_city,
    earliest_recording,
    latest_recording,
    opening_inventory,
    closing_inventory,
    recorded_days,
    known_days,
    unknown_days,
    stockout_days,
    min_inventory,
    max_inventory,
    round(avg_inventory, 2) as avg_inventory
from product_wh_metrics

--The challenge i have with the above CTE is when i used the last value function,
--the null values become the selected value for this function, using "nulls last"
--will still give us the same issue, i did not know how to solve this
