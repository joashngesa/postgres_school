/*
Drill 03 — Monthly procurement activity

Business scenario
The supply chain planning department wants to understand the volume of
procurement commitments initiated across the warehouse network each month.

This investigation measures when procurement activity was initiated,
not when goods were received.

Investigation requirements
Exclude cancelled purchase orders.
*/

        select * from raw.purchase_orders;
create temp table monthly_procurement as
with reporting_month_calc as (
    select
        purchase_order_id,
        date_trunc('month', ordered_at) as reporting_month,
        warehouse_city,
        received_units,
        ordered_units,
        order_status
    from raw.purchase_orders
),
status_order_calcs as (
    select
        purchase_order_id,
        reporting_month,
        warehouse_city,
        received_units,
        ordered_units,
        count(purchase_order_id) filter(
            where received_units is not null
            ) over wnd as completed_po,
        count(purchase_order_id) filter (
            where order_status = 'In Transit')
                over wnd as in_transit_po,
        count(purchase_order_id) filter (
            where order_status = 'Open')
                over wnd as open_po,
        order_status
    from reporting_month_calc
    window wnd as (
                partition by reporting_month, warehouse_city)
),
monthly_wh_tbl as (
    select
        reporting_month,
        warehouse_city,
        count(distinct purchase_order_id) as tot_po,
        sum(ordered_units) as tot_ordered_units,
        completed_po,
        in_transit_po,
        open_po
    from status_order_calcs
    group by reporting_month,
            warehouse_city,
            completed_po,
            in_transit_po,
            open_po
),
source_check as (
    select
        sum(ordered_units) as tot_ordered_units,
        count(purchase_order_id) as po_counts
    from raw.purchase_orders
),
report_check as (
    select
        sum(tot_ordered_units) as report_ordered_units,
        sum(tot_po) as tot_po
    from monthly_wh_tbl
)
select
    reporting_month,
    to_char(reporting_month, 'month') as report_month_name,
    warehouse_city,
    tot_po,
    tot_ordered_units,
    completed_po,
    in_transit_po,
    open_po
from monthly_wh_tbl


--Validation
with source_check as (
    select
        sum(ordered_units) as tot_ordered_units,
        count(purchase_order_id) as po_counts
    from raw.purchase_orders
),
report_check as (
    select
        sum(tot_ordered_units) as report_ordered_units,
        sum(tot_po) as tot_po
    from monthly_procurement
)
select
    tot_ordered_units,
    report_ordered_units,
    tot_ordered_units = report_ordered_units as ordered_units_check,
    po_counts,
    tot_po,
    po_counts = tot_po as po_counts_check
from source_check
cross join report_check
    ;

--Report
select * from monthly_procurement;
