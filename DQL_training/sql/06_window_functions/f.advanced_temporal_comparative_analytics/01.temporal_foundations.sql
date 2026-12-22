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

)
