--Drill 6: Customer revenue movement classification

--Business scenario
--The commercial analytics department wants to investigate customer revenue movement
--across successive reporting periods.

--Management wants to distinguish short-term performance from overall revenue
--development.

--A customer whose current revenue has declined compared with the preceding
--observation may still be performing better than their original baseline.

with customer_calcs_tbl as (
    select
        customer_id,
        reporting_month,
        net_revenue,
        lag(net_revenue) over (partition by customer_id order by
            reporting_month) as previous_revenue,
        first_value(net_revenue) over (partition by customer_id order by
            reporting_month) as first_revenue,
        last_value(net_revenue) over (partition by customer_id order by
            reporting_month rows between unbounded preceding
                and unbounded following) as latest_revenue,
        net_revenue
            -
            lag(net_revenue) over (partition by customer_id order by
            reporting_month) as period_revenue_change,
        net_revenue
            -
            first_value(net_revenue) over (partition by customer_id order by
            reporting_month) as baseline_revenue_change,
        lag(reporting_month) over(partition by customer_id order by
            reporting_month) as previous_month
    from ranking_lab.customer_order_metrics
)
select
    customer_id,
    reporting_month,
    net_revenue,
    previous_revenue,
    first_revenue
    latest_revenue,
    period_revenue_change,
    baseline_revenue_change,
    case
        when previous_revenue is null and previous_month is null
        then 'Initial observation'
        when net_revenue is null or
            previous_revenue is null then 'Insufficient data'
        when period_revenue_change > 0 and
            baseline_revenue_change > 0 then 'Growing'
        when period_revenue_change < 0 and
            baseline_revenue_change > 0 then 'Short term decline'
        when period_revenue_change < 0 and
            baseline_revenue_change < 0 then 'Deteriorating'
        when period_revenue_change = 0 then 'Unchanged'
        else 'Mixed performance'
    end as revenue_status
from customer_calcs_tbl
    ;
--A. Could a customer be classified as Short-Term Decline while having positive
--overall revenue growth?
--yes, the previous di8fference might be negative but the difference withh the first revenue
--might be more significant

--B. Why might a customer fall into Mixed Performance?
--when the baseline revenue change is negative but the period revenue change is positive

--C. How could duplicate customer-month observations affect chronological navigation?
--it changes the order deterministic nature where you do not determine the
--order of the value positions

--D. Why must the classification distinguish a missing previous observation from an
--existing previous observation containing NULL revenue



--Drill 7: Warehouse inventory movement
--Business scenario:
--Warehouse operations wants to investigate inventory movements across historical
--stock snapshots.

--Management is concerned about products whose stock levels have declined
--considerably relative to their initial recorded inventory.

        select
            snapshot_id,
            count(*) as row_count
        from ranking_lab.inventory_snapshots
        group by snapshot_id
        having count(*) > 1;

        select
            min(observed_at) as earliest_observed_at,
            max(observed_at) as latest_observed_at,
            count(*) as total_row_count
        from ranking_lab.inventory_snapshots;

        select * from ranking_lab.inventory_snapshots where available_units is null;
        --no null available_units-this dictates how we will design the CTEs

with warehouse_product_tbl as (
    select
        warehouse_city,
        sku,
        observed_at,
        available_units,
        lag(available_units) over (partition by warehouse_city, sku order by
            observed_at, snapshot_id) as previous_units,
        first_value(available_units) over (partition by warehouse_city, sku order by
            observed_at, snapshot_id) as first_units,
        last_value(available_units) over (partition by warehouse_city, sku order by
            observed_at, snapshot_id rows between unbounded preceding
                and unbounded following) as latest_units,
        available_units
            -
            lag(available_units) over (partition by warehouse_city, sku order by
            observed_at, snapshot_id) as stock_movement,
        available_units
            -
            first_value(available_units) over (partition by warehouse_city, sku order by
            observed_at, snapshot_id) as baseline_movement,
        lag(observed_at) over (partition by warehouse_city, sku order by
            observed_at, snapshot_id) as previous_periods
    from ranking_lab.inventory_snapshots
)
select
    warehouse_city,
    sku,
    observed_at,
    available_units,
    previous_units,
    first_units,
    latest_units,
    stock_movement,
    baseline_movement,
    case
        when previous_units is null and previous_periods is null
            then 'Initial snapshot'
        when available_units is null or previous_units is null
            then 'Insufficient data'
        when stock_movement < 0 and baseline_movement < 0
            then 'Declining inventory'
        when stock_movement > 0 then 'Replenishment'
        when stock_movement = 0 then 'Unchanged'
        else 'Mixed movement'
    end as classification
from warehouse_product_tbl
    ;



--Drill 8: Supplier performance recovery analysis
--Business scenario
--The procurement director wants to identify suppliers that experienced declining
--performance but subsequently recovered.

--The department needs to distinguish suppliers whose latest performance improved
--compared with their previous observation from suppliers whose performance remains
--below their original baseline.

    select supplier_id,count(*) as count from ranking_lab.supplier_performance
        group by supplier_id;

    select record_id, count(*) as count from ranking_lab.supplier_performance
        group by record_id having count(*) > 1;

    select * from ranking_lab.supplier_performance order by supplier_id;

with window_function_tbl as (
    select
        supplier_id,
        first_value(performance_score) over (partition by supplier_id
            order by reporting_month, record_id) as first_score,
        lag(performance_score) over (partition by supplier_id
            order by reporting_month, record_id) as previous_score,
        performance_score as latest_score,
        count(*) over (
            partition by supplier_id) as observation_count,
        performance_score
            -
            lag(performance_score) over (partition by supplier_id
                order by reporting_month, record_id) as latest_change,
        performance_score
            -
            first_value(performance_score) over (partition by supplier_id
            order by reporting_month, record_id) as overall_change,
        row_number() over (partition by supplier_id order by
            reporting_month desc, record_id desc) as ranking
    from ranking_lab.supplier_performance
),
latest_supplier_tbl as (
    select
        supplier_id,
        first_score,
        previous_score,
        latest_score,
        observation_count,
        latest_change,
        overall_change
    from window_function_tbl
    where ranking = 1
),
report_table as (
select
    supplier_id,
    first_score,
    previous_score,
    latest_score,
    observation_count,
    latest_change,
    overall_change,
    case
        when first_score is null
            or previous_score is null
            or latest_score is null then 'Insufficient data'
        when latest_score > previous_score and
            latest_score >= first_score then 'Improved'
        when latest_score > previous_score and
            latest_score < first_score then 'Recovering'
        when latest_score < previous_score and
            latest_score < first_score then 'Deteriorating'
        when latest_score = previous_score then 'No recent change'
        else 'Mixed performance'
    end as recovery_status
from latest_supplier_tbl
),
source_supplier_count as (
    select
        count(distinct supplier_id) as raw_supplier_count
    from ranking_lab.supplier_performance
),
report_supply_count as (
    select
        count(*) as final_rows,
        count(distinct supplier_id) as report_suppliers
    from report_table
),
summary_tbl as (
    select
        raw_supplier_count,
        final_rows,
        report_suppliers,
        raw_supplier_count = final_rows as row_count_matches,
        raw_supplier_count = report_suppliers as customer_count_matches
    from report_supply_count
    cross join source_supplier_count
),
classification_summary_tbl as (
    select
        recovery_status,
        count(*) as count
    from report_table
    group by recovery_status
),
supplier_identifier as (
    select
        distinct supplier_id
    from ranking_lab.supplier_performance
        except
    select
        supplier_id
    from report_table
)
select * from report_table
;





--Drill 9: Shipment event exception engineering
--Business scenario
--The logistics compliance department wants to investigate irregular shipment-event
--sequences.

--The department is particularly concerned about shipping-cost increases occurring
--between successive shipment events.

--Management wants to identify orders whose latest recorded shipping cost exceeds
--their initial recorded shipping cost.

        select
            order_id,
            count(*) as observation_count
        from join_lab.fact_shipment_event
        group by order_id;

        select
            count(*) as total_rows,
            count(distinct order_id) as order_count
        from join_lab.fact_shipment_event;

with tbl_calcs as (
    select
        order_id,
        shipment_event_id,
        event_date,
        shipping_cost,
        lag(event_date) over (partition by order_id order by
            event_date, shipment_event_id) as previous_event_date,
        lag(shipping_cost) over (partition by order_id order by
            event_date, shipment_event_id) as previous_shipping_cost,
        first_value(shipping_cost) over (partition by order_id order by
            event_date, shipment_event_id) as first_shipping_cost,
        last_value(shipping_cost) over (partition by order_id order by
            event_date, shipment_event_id rows between unbounded preceding
                and unbounded following) as latest_shipping_cost,
        count(*) over (partition by order_id) as shipment_event_count,
        shipping_cost
            -
            lag(shipping_cost) over (partition by order_id order by
            event_date, shipment_event_id) as event_cost_change,
        shipping_cost
            -
            first_value(shipping_cost) over (partition by order_id order by
            event_date, shipment_event_id) as current_vs_first_cost_change,
        last_value(shipping_cost) over (partition by order_id order by
            event_date, shipment_event_id rows between unbounded preceding
                and unbounded following)
            -
            first_value(shipping_cost) over (partition by order_id order by
            event_date, shipment_event_id) as order_cost_change
    from join_lab.fact_shipment_event
),
report_tbl as (
    select
        order_id,
        shipment_event_id,
        event_date,
        shipping_cost,
        previous_event_date,
        previous_shipping_cost,
        first_shipping_cost,
        latest_shipping_cost,
        shipment_event_count,
        event_cost_change,
        current_vs_first_cost_change,
        order_cost_change,
        case
            when previous_event_date is null and previous_shipping_cost is null
                then 'Initial event'
            when shipping_cost is null or previous_shipping_cost is null
                then 'Missing cost data'
            when shipping_cost > previous_shipping_cost then 'Cost increase'
            when shipping_cost < previous_shipping_cost then 'Cost decrease'
            when shipping_cost = previous_shipping_cost then 'No change'
        end as event_classification
    from tbl_calcs
),
order_report as (
    select distinct
        order_id,
        shipment_event_count,
        first_shipping_cost,
        latest_shipping_cost,
        order_cost_change,
        count(*) filter (
            where event_classification = 'Cost increase') over (
                partition by order_id
            ) as cost_increase_events,
        count(*) filter (
            where event_classification in (
                    'Cost increase',
                    'Cost decrease',
                    'No change')
            ) over (partition by order_id) as evaluated_comparisons,
        count(*) filter (
            where event_classification = 'Missing cost data') over (
                partition by order_id) as missing_cost_comparisons
    from report_tbl
),
final_grain_check as (
    select distinct
        order_id,
        count(*) as row_count
    from join_lab.fact_shipment_event
    group by order_id
    except
    select distinct
        order_id,
        count(*) as row_count
    from report_tbl
    group by order_id
)
select * from report_tbl
order by order_id



select * from order_report
order by order_id;

