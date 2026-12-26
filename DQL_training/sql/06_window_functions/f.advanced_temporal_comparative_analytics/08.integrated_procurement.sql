        --Inspecting tables
        select * from raw.purchase_orders;
        select * from raw.suppliers;

        --Table grain
        select
            supplier_id,
            count(*) as row_count
        from raw.suppliers
        group by supplier_id
        having count(*) > 1;

create temp table purchase_order_report as
with joined_tbl as (
    select
        po.purchase_order_id as po_id,
        po.supplier_id,
        sp.supplier_name,
        sp.region,
        po.warehouse_city,
        po.ordered_at,
        po.promised_at,
        po.dispatched_at,
        po.received_at,
        po.ordered_units,
        po.received_units,
        po.order_status
    from raw.purchase_orders as po
    left join raw.suppliers as sp
        on po.supplier_id = sp.supplier_id
),
validated as (
    select *
    from joined_tbl
    where received_units is not null
        and ordered_at < dispatched_at
        and dispatched_at < received_at
        and ordered_units > 0
),
duration_calcs as (
    select
        po_id,
        supplier_id,
        supplier_name,
        region,
        warehouse_city,
        date_trunc('month', ordered_at) as reporting_month,
        ordered_units,
        received_units,
        ordered_at,
        promised_at,
        dispatched_at,
        received_at,
        dispatched_at - ordered_at as supp_processing_duration,
        received_at - dispatched_at as transportation_duration,
        received_at - ordered_at as lead_time,
        received_units - ordered_units as qt_variance
    from validated
),
compliance_calc as (
    select
        po_id,
        supplier_id,
        supplier_name,
        region,
        warehouse_city,
        reporting_month,
        ordered_units,
        received_units,
        ordered_at,
        promised_at,
        dispatched_at,
        received_at,
        extract(
            epoch from supp_processing_duration) / 3600 as supp_processing_hrs,
        extract(
            epoch from transportation_duration) / 3600 as transportation_hrs,
        extract(
            epoch from lead_time) / 3600 as lead_time_hrs,
        case
            when received_at <= promised_at then 'compliant_delivery'
            when promised_at is null then 'unknown_delivery_compliance'
            else 'non_compliant delivery'
        end as compliance_status,
        qt_variance
    from duration_calcs
),
--i subracted 5 points from over or under delivery percentage
po_tbl as (
    select
        po_id,
        supplier_id,
        supplier_name,
        region,
        warehouse_city,
        reporting_month,
        ordered_units,
        received_units,
        ordered_at,
        promised_at,
        dispatched_at,
        received_at,
        supp_processing_hrs,
        transportation_hrs,
        lead_time_hrs,
        compliance_status,
        qt_variance,
        case
            when received_units > ordered_units or
                received_units < ordered_units then
                    (100.0 * received_units / nullif(
                        ordered_units, 0)) - 5
            else 100.0 * received_units / nullif(
                        ordered_units, 0)
        end as qt_completion_pct
    from compliance_calc
)
select
    po_id,
    supplier_id,
    supplier_name,
    region,
    warehouse_city,
    reporting_month,
    ordered_units,
    received_units,
    ordered_at,
    promised_at,
    dispatched_at,
    received_at,
    round(supp_processing_hrs, 2) as supp_processing_hrs,
    round(transportation_hrs, 2) as transportation_hrs,
    round(lead_time_hrs, 2) as lead_time_hrs,
    compliance_status,
    qt_variance,
    round(qt_completion_pct, 2) as qt_completion_pct
from po_tbl;


--Deliverable A: Record level investigation
--1 row per eligible purchase order
select * from purchase_order_report;


--Deliverable B: Supplier performance report

create temp table suppliers_performance_report as
with supplier_delivery_calcs as (
    select
        po_id,
        supplier_id,
        supplier_name,
        region,
        warehouse_city,
        reporting_month,
        ordered_units,
        received_units,
        supp_processing_hrs,
        transportation_hrs,
        lead_time_hrs,
        count(po_id) filter(
            where ordered_at is not null) over (
                partition by supplier_id) as completed_po,
        count(po_id) filter(
            where received_units is not null
                and received_at <= promised_at) over (
                    partition by supplier_id) as on_time_deliveries,
        count(po_id) filter(
            where received_units is not null
                and received_at > promised_at) over (
                    partition by supplier_id) as late_deliveries,
        count(po_id) filter(
            where received_units is not null
                and compliance_status = 'non_compliant delivery') over (
                    partition by supplier_id) as non_compliant_deliveries,
        compliance_status
    from purchase_order_report
),
supplier_metrics as (
    select
        supplier_id,
        avg(supp_processing_hrs) as avg_supp_processing_hrs,
        avg(transportation_hrs) as avg_transportation_hrs,
        avg(lead_time_hrs) as avg_lead_time_hrs,
        max(lead_time_hrs) as max_lead_time_hrs,
        sum(ordered_units) as tot_ordered_units,
        sum(received_units) as tot_received_units
    from supplier_delivery_calcs
    group by supplier_id
),
joined_tbl as (
    select distinct
        sdc.supplier_id,
        sdc.supplier_name,
        sdc.region,
        sdc.completed_po,
        spm.avg_supp_processing_hrs,
        spm.avg_transportation_hrs,
        spm.avg_lead_time_hrs,
        spm.max_lead_time_hrs,
        sdc.on_time_deliveries,
        sdc.late_deliveries,
        sdc.non_compliant_deliveries,
        spm.tot_ordered_units,
        spm.tot_received_units
    from supplier_delivery_calcs as sdc
    join supplier_metrics as spm
        on spm.supplier_id = sdc.supplier_id
),
suppliers_report as (
    select
        supplier_id,
        supplier_name,
        region,
        completed_po,
        avg_supp_processing_hrs,
        avg_transportation_hrs,
        avg_lead_time_hrs,
        max_lead_time_hrs,
        on_time_deliveries,
        late_deliveries,
        non_compliant_deliveries,
        tot_ordered_units,
        tot_received_units,
        100.0 * on_time_deliveries / nullif(
            (on_time_deliveries + late_deliveries), 0) as on_time_delivery_pct,
        100.0 * tot_received_units / nullif(
            tot_ordered_units, 0) as qt_fulfillment_pct,
        tot_ordered_units - tot_received_units as tot_qt_variance
    from joined_tbl
)
select
    supplier_id,
    supplier_name,
    region,
    completed_po,
    round(avg_supp_processing_hrs, 2) as avg_supp_processing_hrs,
    round(avg_transportation_hrs, 2) as avg_transportation_hrs,
    round(avg_lead_time_hrs, 2) as avg_lead_time_hrs,
    max_lead_time_hrs,
    on_time_deliveries,
    late_deliveries,
    non_compliant_deliveries,
    tot_ordered_units,
    tot_received_units,
    round(on_time_delivery_pct) as on_time_delivery_pct,
    round(qt_fulfillment_pct) as qt_fulfillment_pct
from suppliers_report;

select * from suppliers_performance_report;


--Deliverable C: Lead time classification
select *,
    case
        when avg_lead_time_hrs > 192.0 then 'critical'
        when avg_lead_time_hrs > 144.0 then 'at risk'
        when avg_lead_time_hrs > 96.0 then 'acceptable'
        else 'efficient'
    end as classification
from suppliers_performance_report;


--Deliverable D: Investigation validation
with validated as (
    select *
    from raw.purchase_orders
    where received_units is not null
        and ordered_at < dispatched_at
        and dispatched_at < received_at
        and ordered_units > 0
),
raw_supplier_count_tbl as (
    select
        count(distinct supplier_id) as raw_supplier_count
    from validated
),
rpt_supplier_count_tbl as (
    select
        --the grain of the table is one supplier per row hence the use of (*)
        count(*) as rpt_supplier_count
    from suppliers_performance_report
),
raw_units_recon as (
    select
        sum(ordered_units) as raw_ordered_units,
        sum(received_units) as raw_received_units
    from validated
),
rpt_units_recon as (
    select
        sum(tot_ordered_units) as rpt_ordered_units,
        sum(tot_received_units) as rpt_received_units
    from suppliers_performance_report
),
source_records as (
    select
        count(distinct supplier_id) as source_supplier_count
    from raw.purchase_orders
)
select
    raw_supplier_count,
    rpt_supplier_count,
    raw_ordered_units,
    raw_received_units,
    rpt_ordered_units,
    rpt_received_units,
    source_supplier_count
from raw_supplier_count_tbl
cross join rpt_supplier_count_tbl
cross join raw_units_recon
cross join rpt_units_recon
cross join source_records

select * from purchase_order_report;
select * from suppliers_performance_report;
/*
--Deliverable E: Business interpretation
1. More than half of the suppliers were compliant with the delivery expectations
with only 3 out of 8 failing to meet the compliance expectations and two incidences
of quantity variance.
2. the suppliers delivery time had only two late deliveries out of 6, making 33%
of the validated suppliers.
3. The supplier rating rates majority of the suppliers as risky meaning they fail
to meet the company set standards. Their lead time rating should be ivestigated. 3
suppliers were classified as 'at risk', one 'critical' and only two 'acceptable'
*/
