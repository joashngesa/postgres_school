--Block D :
--Drill 1: Customer revenue: previous vs baseline

--Business scenario
--The commercial analytics department wants to determine whether customers
--are improving relative to their previous recorded revenue and their original
--revenue baseline.

--Management recognizes that a customer can experience a short-term decline
--while remaining above their initial revenue.

--Analyze each customer's history across all markets
--Handle customers without previous observations

select
    customer_id,
    market,
    reporting_month,
    net_revenue,
    lag(net_revenue) over (partition by customer_id order by
        reporting_month) as previous_revenue,
    first_value(net_revenue) over (partition by customer_id order by
        reporting_month) as first_revenue,
    net_revenue - lag(net_revenue) over (partition by customer_id order by
        reporting_month) as period_change,
    net_revenue - first_value(net_revenue) over (partition by customer_id order by
        reporting_month) as baseline_change
from ranking_lab.customer_order_metrics
    ;
--Yes, period change is calculated from previous revenue and baseline change is
--calculated from first value in which both can have different values

--first previous revenue is always null which results to null when the value is
--subtracted to give period change whereas baseline change subtracts first value from
--the first_revenue, whichb results to zero

--Each customers history will be analyzed by each market opposed to across all the markets




--Drill 2: Driver performance-previous, current and latest

--Business scenario
--Fleet operations wants to monitor individual drivers' monthly performance while
--comparing each observation against their latest recorded performance.

--The department wants to identify whether a driver has improved compared with their
--previous observation and how far each historical score is from their latest score

        --Investigate table:
        select
            driver_id,
            reporting_month,
            count(*) as row_count
        from ranking_lab.fleet_delivery_performance_history
        group by driver_id,
                reporting_month
        having count(*) > 1;
select
    driver_id,
    depot,
    reporting_month,
    on_time_pct,
    lag(on_time_pct) over(partition by driver_id order by
        reporting_month) as previous_on_time_pct,
    last_value(on_time_pct) over (partition by driver_id order by
        reporting_month  rows between unbounded preceding
            and unbounded following) as latest_on_time_pct,
    on_time_pct - lag(on_time_pct) over(partition by driver_id order by
        reporting_month) as ontime_pct_change,
    on_time_pct - last_value(on_time_pct) over (partition by driver_id order by
        reporting_month  rows between unbounded preceding
            and unbounded following) as overall_ontime_pct_change
from ranking_lab.fleet_delivery_performance_history
    ;



--Drill 3: Shipment event sequence investigation
--Business scenario
--The logistics monitoring department wants to study the progression of shipping
--costs across shipment events associated with individual orders.

--Management wants to understand how costs evolve from one event to another while
--maintaining visibility of the first and latest recorded costs.

        select
            count(distinct order_id) as order_count,
            count(shipment_event_id) as shipment_event_count,
            count(*) as tot_rows_count
        from join_lab.fact_shipment_event
            ;

select
    order_id,
    shipment_event_id,
    event_date,
    shipping_cost,
    lag(shipping_cost) over (partition by order_id order by
        event_date, shipment_event_id) as previous_shipping_cost,
    lead(shipping_cost) over (partition by order_id order by
        event_date, shipment_event_id) as next_shipping_cost,
    first_value(shipping_cost) over (partition by order_id order by
        event_date, shipment_event_id) as first_shipping_cost,
    last_value(shipping_cost) over (partition by order_id order by
        event_date, shipment_event_id rows between unbounded preceding
            and unbounded following) as latest_shipping_cost,
    shipping_cost - lag(shipping_cost) over (partition by order_id order by
        event_date, shipment_event_id) as cost_change
from join_lab.fact_shipment_event
    ;

--because it is the first occurence, the previous event does not exist yet

--because it is the last value in the list, which means the next value does not exist
--hence the null

--No, the real value of the previous row might be null

--yes

--it would change the study scope from shipment events to orders



--Drill 4: Depot level monthly performance trends
--Business scenario
--The transportation director wants to evaluate the performance of the company's
--depots over successive reporting months.

--The objective is to measure short-term improvement and longer-term movement
--relative to each depot's initial performance

with depo_avg_ontime_tbl as (
    select
        depot,
        reporting_month,
        avg(on_time_pct) as avg_ontime_pct
    from ranking_lab.fleet_delivery_performance_history
    group by depot,
            reporting_month
),
depo_first_previous_tbl as (
    select
        depot,
        reporting_month,
        avg_ontime_pct,
        lag(avg_ontime_pct) over (partition by depot order by
            reporting_month) as previous_avg_ontime_pct,
        first_value(avg_ontime_pct) over (partition by depot order by
            reporting_month) as first_avg_ontime_pct,
        avg_ontime_pct - lag(avg_ontime_pct) over (partition by depot order by
            reporting_month) as monthly_change,
        avg_ontime_pct - first_value(avg_ontime_pct) over (partition by depot order by
            reporting_month) as baseline_change
    from depo_avg_ontime_tbl
)
select
    depot,
    reporting_month,
    round(avg_ontime_pct, 2) as avg_ontime_pct,
    round(previous_avg_ontime_pct, 2) as previous_avg_ontime_pct,
    round(first_avg_ontime_pct, 2) as first_avg_ontime_pct,
    round(monthly_change, 2) as monthly_change,
    round(baseline_change, 2) as baseline_change
from depo_first_previous_tbl
    ;
--That would give the previous values of individual drivers as opposed to depots analysis

--1 row per driver_id and reporting month

--1 row per depot and reporting month

--Driver level analysis does not give the broader view of the performance, it does not
--feed us enough analysis on depo performance

--Check the grain validation for both tables



--Drill 5: Supplier performance: Missing months snd missing scores

--Business scenario
--The procurement analytics department is investigating irregular supplier reporting
--histories.
--Some suppliers have missing performance scores.
--Others may have missing reporting months.

--Management wants to distinguish:
    -- A supplier's first recorded observation.
    -- A missing performance score.
    -- A gap between recorded reporting months.
    -- A normal sequence of consecutive monthly observations.

    select
        record_id,
        count(*) as row_count
    from ranking_lab.supplier_performance
    group by record_id
    having count(*) > 1;

with supplier_metrics_tbl as (
    select
        supplier_id,
        region,
        reporting_month,
        performance_score,
        lag(reporting_month) over (partition by supplier_id order by
            reporting_month, record_id) as previous_month,
        lag(performance_score) over (partition by supplier_id order by
            reporting_month, record_id) as previous_score,
        performance_score - lag(performance_score) over (partition by supplier_id order by
            reporting_month, record_id) as score_change
    from ranking_lab.supplier_performance
),
month_gaps_calcs as (
    select
        supplier_id,
        region,
        reporting_month,
        performance_score,
        previous_month,
        previous_score,
        score_change,
        case
            when previous_month is null then null
            else (
                (extract(year from reporting_month) * 12 +
                    extract(month from reporting_month))
                    -
                (extract(year from previous_month) * 12 +
                    extract(month from previous_month))
            )
        end as dates_difference
    from supplier_metrics_tbl
),
classification_tbl as (
    select
        supplier_id,
        region,
        reporting_month,
        performance_score,
        previous_month,
        previous_score,
        score_change,
        case
            when previous_month is null and
                previous_score is null then 'First observation'
            when performance_score is null then 'Missing current score'
            when previous_score is null then 'Missing previous score'
            when dates_difference > 1 then 'Reporting gap'
            else 'Consecutive observations'
        end as reporting_status
    from month_gaps_calcs
)
select
    supplier_id,
    region,
    reporting_month,
    performance_score,
    previous_month,
    previous_score,
    score_change,
    reporting_status
from classification_tbl
    ;
--Missing score is a score value not provided & missing reporting month are months that
--are skipped in the order by column sequence.

--previous score can be null because that is the value of that particular row.

--reporting status of march should be 'reporting gap'

--We use a column tie breaker in the order by window frame. In this table we used
--record_id which is suitable for perfect tie breaking but not perfectly suitable for
--sequence generation

--when the score is null
