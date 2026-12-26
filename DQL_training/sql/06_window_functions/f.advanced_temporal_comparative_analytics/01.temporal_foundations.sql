/*
Drill 01 — Procurement duration engineering
Department: Procurement and transportation

Source: raw.purchase_orders
Business scenario
The procurement manager wants to understand how long suppliers take to dispatch purchase orders and how much additional time transportation consumes.

The organization currently measures only the total procurement lead time. Management wants to separate that duration into its constituent stages.
Investigation requirements
For every purchase order classified as Received, calculate:
- Supplier processing duration.
- Transportation duration.
- Total procurement lead time.
- Total supplier processing hours.
- Total transportation hours.
- Total procurement lead-time hours.
- Total procurement lead time expressed in 24-hour days.
Round numerical durations to two decimal places.
*/

        --Investigate the table
        select * from raw.purchase_orders;

        select
            purchase_order_id,
            count(*) as row_count
        from raw.purchase_orders
        group by purchase_order_id
        having count (*) > 1;

with received_orders as (
    select
        purchase_order_id,
        supplier_id,
        warehouse_city,
        ordered_at,
        promised_at,
        dispatched_at,
        received_at,
        order_status
    from raw.purchase_orders
    where order_status = 'Received'
),
duration_metrics as (
    select
        purchase_order_id,
        supplier_id,
        warehouse_city,
        ordered_at,
        promised_at,
        dispatched_at,
        received_at,
        dispatched_at - ordered_at as supplier_processing_duration,
        received_at - dispatched_at as transportation_duration,
        received_at - ordered_at as tot_lead_time
    from received_orders
),
time_calcs as (
    select
        purchase_order_id as po_id,
        supplier_id,
        warehouse_city,
        ordered_at,
        promised_at,
        dispatched_at,
        received_at,
        supplier_processing_duration as sup_processing_time,
        transportation_duration as transit_time,
        tot_lead_time,
        extract(
            epoch from supplier_processing_duration) / 3600 as sup_processing_hrs,
        extract(
            epoch from transportation_duration) / 3600 as transit_hrs,
        extract(
            epoch from tot_lead_time) / 3600 as lead_time_hrs,
        extract(
            day from tot_lead_time) as lead_time_days
    from duration_metrics
)
select
    po_id,
    supplier_id,
    warehouse_city,
    ordered_at,
    promised_at,
    dispatched_at,
    received_at,
    sup_processing_time,
    transit_time,
    tot_lead_time,
    round(sup_processing_hrs, 2) as sup_processing_hrs,
    round(transit_hrs, 2) as transit_hrs,
    round(lead_time_hrs, 2) as lead_time_hrs,
    lead_time_days
from time_calcs;
