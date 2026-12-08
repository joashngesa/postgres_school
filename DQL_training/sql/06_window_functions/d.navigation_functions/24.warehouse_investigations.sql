/*
Drill 2: Warehouse inventory concentration
Business scenario
The warehouse operations director wants to understand how inventory is
distributed across product categories within individual warehouses.

Management is concerned that some warehouses may have excessive inventory
concentration in particular categories.

Business requirements
Determine the total available units for every product category within each
warehouse, the warehouse's total available units, the category's percentage
contribution to warehouse inventory and its inventory rank within that warehouse.

Validation requirements
Confirm that category inventory totals reconcile with warehouse inventory totals
and that contribution percentages reconcile appropriately.

Before aggregating, inspect whether the table contains repeated inventory snapshots.
Do not sum inventory across different snapshot dates without establishing that
doing so is appropriate

Expected grain: One warehouse-category combination.
*/

    --Investigate table
    select * from ranking_lab.warehouse_inventory;

    select
        inventory_id,
        count(*) as row_count
    from ranking_lab.warehouse_inventory
    group by inventory_id
    having count(*) > 1;

with warehouse_category_metrics as (
    select distinct
        warehouse_city,
        category,
        sum(available_units) over (
            partition by category, warehouse_city) as category_available_units,
        sum(available_units) over (
            partition by warehouse_city) as warehouse_available_units
    from ranking_lab.warehouse_inventory
    order by warehouse_city,
            category
),
contribution_pct_tbl as (
    select
        warehouse_city,
        category,
        category_available_units,
        warehouse_available_units,
        100.0 * category_available_units / nullif(
            warehouse_available_units, 0) as inventory_contribution_pct,
        row_number() over(partition by warehouse_city
            order by category_available_units desc) as ranking
--desc is used to rank more concentration of units as first in ranking. This aligns
--with our next classification where top rated will be highly concentrated
    from warehouse_category_metrics
),
classification_tbl as (
    select
        warehouse_city,
        category,
        category_available_units,
        warehouse_available_units,
        inventory_contribution_pct,
        ranking,
        case
            when inventory_contribution_pct >= 50 then 'Highly concentrated'
            when inventory_contribution_pct >= 30 then 'Significant concentration'
            when inventory_contribution_pct >= 15 then 'Moderate concentration'
            else 'Low concentration'
        end as classification
    from contribution_pct_tbl
),
validation as (
    select
        sum(category_available_units) over(
            partition by warehouse_city
        )as tot_category_units,
        warehouse_available_units,
        sum(category_available_units) over(
            partition by warehouse_city) =
                warehouse_available_units as validation_check,
        abs(sum(inventory_contribution_pct) over (
            partition by warehouse_city)) - 100.0 < 0.01 as pct_check
    from classification_tbl
)
select
    warehouse_city,
    category,
    category_available_units,
    warehouse_available_units,
    round(inventory_contribution_pct, 2) as inventory_contribution_pct,
    ranking,
    classification
from classification_tbl;
