/*
Drill 2: Chronological integrity investigation
An order cannot legitimately be dispatched before it is created, and goods
cannot ordinarily be received before they are dispatched within this simplified
business process.

When these inconsistencies appear, they can distort lead-time statistics and
supplier performance evaluations.

The data quality team wants a transparent investigation before allowing
procurement records into analytical reports.
*/

        select count(*) from raw.purchase_orders;

create temp table sequence_validity as
with classification_tbl as (
    select
        purchase_order_id,
        ordered_at,
        promised_at,
        dispatched_at,
        received_at,
        order_status,
        case
            when dispatched_at < ordered_at then 'invalid dispatch chronology'
            when received_at < dispatched_at then 'invalid receipt chronology'
            when received_at < ordered_at then 'invalid order-to-receipt chronology'
            when order_status = 'Received' and
                (ordered_at is null or
                dispatched_at is null or
                received_at is null) then 'incomplete lifecycle'
            when order_status = 'Received' and
                (ordered_at < dispatched_at or
                dispatched_at < received_at) then 'valid completed lifecycle'
            when (order_status = 'In transit' or order_status = 'Open')
                and received_at is null then 'Incomplete but expected'
            else 'excluded'
        end as classification
    from raw.purchase_orders
)
select
    *
from classification_tbl

--Report A
select * from sequence_validity;

--Report B
with tot_source_count as (
    select
        count(*) as source_count
    from raw.purchase_orders
),
tot_report_count as (
    select
        count(*) as report_count
    from sequence_validity
),
classification_count as (
    select
        classification,
        count(*) as classes_count
    from sequence_validity
    group by classification
)
select
    source_count,
    report_count,
    sum(classes_count) over () as classes_count,
    (source_count = report_count)
        and (source_count = sum(classes_count) over ()) as validity_check
from classification_count
cross join tot_report_count
cross join tot_source_count;
