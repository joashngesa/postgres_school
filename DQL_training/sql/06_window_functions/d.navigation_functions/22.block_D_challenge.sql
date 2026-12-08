--Drill 10: Fleet intelligence report

--Business scenario
--The transportation director wants a comprehensive driver performance report that
--combines historical performance, short-term changes, and overall performance trends.

--The report must support comparisons between individual drivers and their operating
--depots.

        select
            count(distinct driver_id) as driver_count
        from ranking_lab.fleet_delivery_performance_history;

with base_data as (
    select
        driver_id,
        depot,
        reporting_month,
        on_time_pct
    from ranking_lab.fleet_delivery_performance_history
    order by driver_id
),
depo_latest_month as (
    select
        depot,
        max(reporting_month) as latest_reporting_month
    from base_data
    group by depot
),
depo_latest_avg_tbl as (
    select
        bd.depot,
        dlm.latest_reporting_month,
        avg(bd.on_time_pct) as latest_depo_avg
    from base_data as bd
    join depo_latest_month as dlm
        on dlm.depot = bd.depot
        and bd.reporting_month = dlm.latest_reporting_month
    group by bd.depot,
            dlm.latest_reporting_month
),
driver_tbl as (
    select
        driver_id,
        depot,
        first_value(reporting_month) over (partition by driver_id order by
            reporting_month) as first_reporting_month,
        last_value(reporting_month) over (partition by driver_id order by
            reporting_month rows between unbounded preceding
                and unbounded following) as latest_reporting_month,
        first_value(on_time_pct) over (partition by driver_id order by
            reporting_month) as first_on_time_pct,
        lag(on_time_pct) over (partition by driver_id order by
            reporting_month) as previous_on_time_pct,
        on_time_pct as latest_on_time_pct,
        count(*) over (partition by driver_id) as observation_count,
        on_time_pct
            -
            lag(on_time_pct) over (partition by driver_id order by
            reporting_month) as recent_change,
        on_time_pct
            -
            first_value(on_time_pct) over (partition by driver_id order by
            reporting_month) as overall_change,
        row_number() over (partition by driver_id order by
            reporting_month desc) as ranking
    from base_data
),
driver_depo_tbl as (
    select
        dtb.driver_id,
        dtb.depot,
        dtb.first_reporting_month,
        dtb.latest_reporting_month,
        dtb.first_on_time_pct,
        dtb.previous_on_time_pct,
        dtb.latest_on_time_pct,
        dtb.observation_count,
        dtb.recent_change,
        dtb.overall_change,
        dla.latest_depo_avg,
        dtb.latest_on_time_pct - dla.latest_depo_avg as driver_minus_depo
    from driver_tbl as dtb
    left join depo_latest_avg_tbl as dla
        on dla.depot = dtb.depot
    where dtb.ranking = 1
),
classification_tbl as (
    select
        driver_id,
        depot,
        first_reporting_month,
        latest_reporting_month,
        first_on_time_pct,
        previous_on_time_pct,
        latest_on_time_pct,
        observation_count,
        recent_change,
        overall_change,
        round(latest_depo_avg, 2) as latest_depo_avg,
        round(driver_minus_depo, 2) as driver_minus_depo,
        case
            when observation_count < 2 then 'Insufficient history'
            when first_on_time_pct is null or
                previous_on_time_pct is null or
                    latest_on_time_pct is null then 'Insufficient data'
            when recent_change > 0 and overall_change > 0
                then 'Consistently Improving'
            when recent_change < 0 and overall_change > 0
                then 'Recent Deterioration'
            when recent_change > 0 and overall_change < 0
                then 'Recovering'
            when recent_change < 0 and overall_change < 0
                then 'Consistently Declining'
            when recent_change = 0 and overall_change = 0
                then 'Stable'
            else 'Mixed Performances'
        end as classification
    from driver_depo_tbl
),
source_driver_validation as (
    select
        count(distinct driver_id) as source_driver
    from base_data
),
report_driver_validation as (
    select
        count(*) as report_rows,
        count(distinct driver_id) as report_drivers
    from classification_tbl
),
driver_validation as (
    select
        source_driver,
        report_rows,
        report_drivers,
        report_rows = report_drivers as driver_match_count,
        source_driver = report_rows as rows_count_match
    from source_driver_validation
    cross join report_driver_validation

),
duplicate_driver_validation as (
    select
        driver_id,
        count(*) as row_count
    from classification_tbl
    group by driver_id
    having count (*) > 1
),
missing_driver_validation as (
    select distinct
        driver_id
    from base_data
    except
    select
        driver_id
    from classification_tbl
),
unexpected_driver_validation as (
    select
        driver_id
    from classification_tbl
    except
    select
        driver_id
    from base_data
),
classification_validation as (
    select
        driver_id,
        classification
    from classification_tbl
    where classification is null or
        classification not in (
            'Insufficient History',
            'Insufficient Data',
            'Consistently Improving',
            'Recent Deterioration',
            'Recovering',
            'Consistently Declining',
            'Stable',
            'Mixed Performance'
        )
)
--assist with depot accuracy & null preservation validation
select * from classification_tbl
order by driver_id;

--A. Why would applying AVG(on_time_pct) directly inside a driver-level aggregation
--potentially give the wrong depot-level result?
--that would be finding the average between drivers as opposed to finding average
--amongst depots

--B. Why must we distinguish the latest driver observation from the latest depot
--reporting month?
--they represent different values, latest observation refers to the last report
--from the whole data set whereas latest reporting month represent all observations
--done in the last reporting month of the driver

--C. Could a driver have +ve recent improvement but negative overall improvement?
--yes

--D. What is the difference between a missing previous observation and a previous
--observation whose performance value is NULL?
--Missing previous observation refers to non existence of the previous value because
--the current row is the first in position. A null value exists and it is provided to
--be null

--E. Why should the final join between driver-level and depot-level results be
--validated for cardinality?
--in case their has been a fan-out causing duplication of values

--F. What additional information would you require before treating this report
--as suitable for production operational decision-making?
--we could add one or two depot metrics like maximum per latest month
