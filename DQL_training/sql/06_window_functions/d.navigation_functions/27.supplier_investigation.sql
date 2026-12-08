--Drill 05: Procurement executive investigations

        --Table check
        select * from ranking_lab.supplier_performance;

        --Table grain check
        select
            record_id,
            count(*) as row_count
        from ranking_lab.supplier_performance
        group by record_id
        having count(*) > 1;

        select
            supplier_id,
            count(*) as row_count
        from ranking_lab.supplier_performance
        group by supplier_id;

create temp table supplier_records as
with base_tbl as(
    select
        supplier_id,
        reporting_month,
        performance_score,
        count(*) filter(where performance_score is not null
            ) over (partition by supplier_id, reporting_month) as rated_observations,
        count(*) filter(where performance_score is null
            ) over (partition by supplier_id, reporting_month) as unrated_observations
    from ranking_lab.supplier_performance
),
avg_performance_tbl as (
    select
        supplier_id,
        reporting_month,
        rated_observations,
        unrated_observations,
        avg(performance_score) as avg_score
    from base_tbl
    group by supplier_id,
            reporting_month,
            rated_observations,
            unrated_observations
),
supplier_metrics as (
    select
        supplier_id,
        reporting_month,
        avg_score as current_performance,
        lag(avg_score) over (partition by supplier_id
            order by reporting_month) as previous_performance,
        first_value(avg_score) over (partition by supplier_id
            order by reporting_month) as baseline_performance,
        row_number() over (partition by supplier_id order by
            reporting_month desc) as periods,
        avg(avg_score) over (partition by reporting_month) as benchmark,
        rated_observations,
        unrated_observations
    from avg_performance_tbl
),
changes_tbl as (
    select
        supplier_id,
        reporting_month,
        current_performance,
        previous_performance,
        current_performance - previous_performance as historical_change,
        baseline_performance,
        current_performance - baseline_performance as baseline_change,
        benchmark,
        current_performance - benchmark as benchmark_difference,
        case
            when current_performance is not null then
                dense_rank() over (partition by reporting_month order by
                    current_performance desc nulls last)
        end as ranking,
        row_number() over (partition by supplier_id order by
            reporting_month) as observation_number
        periods,
        rated_observations,
        unrated_observations
    from supplier_metrics
),
classification_tbl as (
    select
        supplier_id,
        reporting_month,
        current_performance,
        previous_performance,
        historical_change,
        baseline_performance,
        baseline_change,
        benchmark as network_benchmark,
        benchmark_difference,
        periods,
        ranking,
        rated_observations,
        unrated_observations,
        observation_number,
        case

            when current_performance is null then 'Unrated'
            when observation_number = 1 then 'Insufficient history'
            when historical_change <= -10
                and current_performance < benchmark then 'Critical'
            when historical_change <= -10 then 'Deteriorating'
            when current_performance < benchmark then 'Underperforming'
            when historical_change > 0 then 'Improving'
            else 'Monitor'
        end as classification
    from changes_tbl
),
report_grain_check as (
    select
        supplier_id,
        reporting_month,
        count(*) as row_count
    from classification_tbl
    group by supplier_id,
            reporting_month
    having count(*) > 1
),
source_supplier_validation as (
    select
        count(distinct supplier_id) as source_supplier_count
    from ranking_lab.supplier_performance
),
report_supplier_validation as (
    select
        count(distinct supplier_id) as final_supplier_count
    from classification_tbl
),
supplier_validation as (
    select
        source_supplier_count,
        final_supplier_count,
        source_supplier_count = final_supplier_count as supplier_validation_check
    from source_supplier_validation
    cross join report_supplier_validation
),
source_rating_validation as (
    select
        count(*) filter (where performance_score is not null) as source_rated_tot,
        count(*) filter (where performance_score is null) as source_unrated_tot,
        count(*) as tot_rows
    from ranking_lab.supplier_performance
),
report_rating_validation as (
    select
        sum(rated_observations) as final_tot_rated,
        sum(unrated_observations) as final_tot_unrated
    from classification_tbl
),
rating_validation as (
    select
        source_rated_tot,
        source_unrated_tot,
        final_tot_rated,
        final_tot_unrated,
        source_rated_tot = final_tot_rated as rated_validation,
        source_unrated_tot = final_tot_unrated as unrated_validation
    from source_rating_validation
    cross join report_rating_validation
)
select
    supplier_id,
    reporting_month,
    round(current_performance, 2) as current_performance,
    round(previous_performance, 2) as previous_performance,
    round(historical_change, 2) as historical_change,
    round(baseline_performance, 2) as baseline_performance,
    round(baseline_change, 2) as baseline_change,
    round(network_benchmark, 2) as network_benchmark,
    round(benchmark_difference, 2) as benchmark_difference,
    periods as period_ranking,
    ranking,
    rated_observations,
    unrated_observations,
    classification
from classification_tbl
order by supplier_id,
        reporting_month

--Deliverable A: Supplier investigations report
select * from supplier_records;

select
    classification,
    count(*) as counts
from supplier_records
group by classification;

select
    supplier_id,
    classification,
    count(*) as counts
from supplier_records
group by supplier_id,
        classification
order by supplier_id;

--Deliverable B: Management intervention report
select *
from supplier_records
where period_ranking = 1
    and classification in (
        'Critical',
        'Deteriorating',
        'Underperforming'
    );

--Missing data quality report
select
    reporting_month,
    sum(rated_observations + unrated_observations)
        as total_source_observations,
    sum(rated_observations)
        as rated_observations,
    sum(unrated_observations)
        as unrated_observations,
    count(*) as supplier_month_combinations,
    count(*) filter (
        where rated_observations > 0
    ) as rated_supplier_months,
    count(*) filter (
        where rated_observations = 0
    ) as unrated_supplier_months
from supplier_records
group by reporting_month
order by reporting_month;
