/*
        DRILL 1: Supplier performance & reporting reliability
    Busieness scenario
The procurement director suspects that some regions are reporting strong
supplier performance despite having incomplete performance evaluations.

Management wants to investigate both performance and reporting reliability
before making regional comparisons.
Business requirements
For every region and reporting month, determine:
- Total performance observations.
- Number of rated observations.
- Number of unrated observations.
- Average performance score among rated observations.
- Percentage of observations successfully rated.
- Regional performance rank within each reporting month, based on average
performance score.
- Reporting reliability classification.

Validation requirement: Demonstrate that rated and unrated observations
reconcile with the source population.
*/

    --Investigate the table grain
    select
        record_id,
        count(*) as row_count
    from ranking_lab.supplier_performance
    group by record_id
    having count(*) > 1;


with observations_tbl as (
    select distinct
        region,
        reporting_month,
        count(*) over (partition by region, reporting_month) as tot_observations,
        count(*) filter (
            where performance_score is not null
            )over (partition by region, reporting_month) as valued_score,
        count(*) filter (
            where performance_score is null
            )over (partition by region, reporting_month)as null_score,
        avg(performance_score) over (
            partition by region, reporting_month) as avg_performance_score
    from ranking_lab.supplier_performance
    order by region
),
regional_performance_rank as (
    select
        region,
        reporting_month,
        tot_observations,
        valued_score,
        null_score,
        avg_performance_score,
        case
            when avg_performance_score is not null then
            row_number() over (partition by reporting_month
                order by avg_performance_score desc nulls last)
        end as regional_ranking
    from observations_tbl
),
coverage_pct_tbl as (
    select
        region,
        reporting_month,
        tot_observations,
        valued_score,
        null_score,
        avg_performance_score,
        regional_ranking,
        100.0 * valued_score / nullif(
            tot_observations, 0) as coverage_pct
    from regional_performance_rank
),
classification_tbl as (
    select
        region,
        reporting_month,
        tot_observations,
        valued_score,
        null_score,
        avg_performance_score,
        regional_ranking,
        coverage_pct,
        case
            when coverage_pct >= 100.0 then 'Complete'
            when coverage_pct >= 90.0 then 'Reliable'
            when coverage_pct >= 75.0 then 'Incomplete'
            else 'Critical'
        end as classification
    from coverage_pct_tbl
),
source_population as (
    select
        count(*) as source_row_count
    from ranking_lab.supplier_performance
),
rating_counts as (
    select
        sum(valued_score) as rated_counts,
        sum(null_score) as unrated_counts
    from classification_tbl
),
validation as (
    select
        source_row_count,
        rated_counts,
        unrated_counts,
        ((unrated_counts + rated_counts) = source_row_count) as validation_check
    from source_population
    cross join rating_counts
)
select
    region,
    reporting_month,
    tot_observations,
    valued_score as rated_observations,
    null_score as unrated_observations,
    round(avg_performance_score, 2) as avg_performance_score,
    regional_ranking,
    round(coverage_pct) as coverage_pct,
    classification
from classification_tbl;
