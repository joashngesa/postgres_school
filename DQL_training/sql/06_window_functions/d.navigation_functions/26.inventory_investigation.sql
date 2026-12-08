/*
Drill 04: Inventory deterioration investigation
Business scenario
The inventory planning department wants to identify inventory positions
experiencing significant deterioration relative to their historical levels.

Management recognizes that a recent inventory decline does not necessarily
indicate that inventory is below its original baseline.
Business requirements
For each inventory position and recorded snapshot date, determine the
current inventory level, previous recorded inventory level, original
recorded inventory level, absolute change from the previous observation,
absolute change from the baseline and percentage change from the previous
observation.
*/
    select
        snapshot_id,
        count(*) as row_count
    from ranking_lab.inventory_snapshots
    group by snapshot_id
    having count(*) > 1;

    select * from ranking_lab.inventory_snapshots

with history_tbl as (
    select
        snapshot_id,
        sku,
        observed_at as snapshot_date,
        available_units as current_units,
        lag(available_units) over (partition by sku
            order by observed_at) as previous_inventory,
        first_value(available_units) over (partition by sku
            order by observed_at) as baseline_inventory
    from ranking_lab.inventory_snapshots
),
inventory_changes_tbl as (
    select
        snapshot_id,
        sku,
        snapshot_date,
        current_units,
        previous_inventory,
        baseline_inventory,
        current_units - previous_inventory as previous_inventory_change,
        current_units - baseline_inventory as baseline_inventory_change,
        100.0 * (current_units - previous_inventory) / nullif(
            previous_inventory, 0) as previous_inventory_change_pct
    from history_tbl
),
classification_tbl as (
    select
        snapshot_id,
        sku,
        snapshot_date,
        current_units,
        previous_inventory,
        baseline_inventory,
        previous_inventory_change,
        baseline_inventory_change,
        previous_inventory_change_pct,
        case
            when previous_inventory is null then 'Initial observation'
            when previous_inventory_change <= -20 then 'Critical decline'
            when previous_inventory_change < 0 then 'Moderate decline'
            when previous_inventory_change = 0 then 'Stable'
            when previous_inventory_change > 0 then 'Improving'
            else 'Undefined'
        end as classification
    from inventory_changes_tbl
),
second_report as (
    select *
    from classification_tbl
    where classification = 'Critical decline'
        and current_units < baseline_inventory
)
select
    snapshot_id,
    sku,
    snapshot_date,
    current_units,
    previous_inventory,
    baseline_inventory,
    previous_inventory_change,
    baseline_inventory_change,
    round(previous_inventory_change_pct, 2) as previous_inventory_change_pct,
    classification
from classification_tbl
