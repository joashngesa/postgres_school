/*
Drill 03: Customer commercial performance investigations

Business scenario
Management wants to understand how individual customers contribute to monthly
commercial performance across the entire business.

The commercial director wants customers evaluated across all markets rather
than separately within individual markets.

Business requirements
For each customer and reporting month, determine:
- Total recorded customer net revenue.
- Total company net revenue for that month.
- Customer percentage contribution to monthly company revenue.
- Customer revenue rank within the reporting month.
- Previous recorded monthly customer revenue.
- Absolute and percentage revenue change.
- Revenue movement classification.
*/
    --Investigate table
    select
        customer_id,
        market,
        reporting_month,
        count(*) as count_row
    from ranking_lab.customer_order_metrics
    group by customer_id,
            market,
            reporting_month
    having count(*) > 1;

    select
        min(reporting_month) as earliest_month,
        max(reporting_month) as latest_month
    from ranking_lab.customer_order_metrics;

    select * from ranking_lab.customer_order_metrics;

with customer_monthly_revenue_tbl as (
    select
        customer_id,
        reporting_month,
        sum(net_revenue) as customer_monthly_revenue
    from ranking_lab.customer_order_metrics
    group by customer_id,
            reporting_month
),
contribution_pct_tbl as (
    select
        customer_id,
        reporting_month,
        customer_monthly_revenue,
        sum(customer_monthly_revenue) over (
            partition by reporting_month) as company_monthly_revenue,
        100.0 * customer_monthly_revenue / nullif(
            sum(customer_monthly_revenue) over (
            partition by reporting_month), 0) as revenue_contribution_pct
    from customer_monthly_revenue_tbl
),
customer_ranking as (
    select
        customer_id,
        reporting_month,
        customer_monthly_revenue,
        company_monthly_revenue,
        revenue_contribution_pct,
        row_number() over (partition by reporting_month
            order by customer_monthly_revenue desc) as ranking,
        --with 1 being the customer with highest monthly_revenue
        lag(customer_monthly_revenue) over (partition by customer_id
            order by reporting_month) as previous_customer_revenue
    from contribution_pct_tbl
),
revenue_change_tbl as (
    select
        customer_id,
        reporting_month,
        customer_monthly_revenue,
        company_monthly_revenue,
        revenue_contribution_pct,
        ranking,
        previous_customer_revenue,
        (customer_monthly_revenue -
            previous_customer_revenue) as revenue_change,
        100.0 * (customer_monthly_revenue -
            previous_customer_revenue) / nullif(
                previous_customer_revenue, 0) as revenue_change_pct
    from customer_ranking
),
classification_tbl as (
    select
        customer_id,
        reporting_month,
        customer_monthly_revenue,
        company_monthly_revenue,
        revenue_contribution_pct,
        ranking,
        previous_customer_revenue,
        revenue_change,
        revenue_change_pct,
        case
            when previous_customer_revenue is null then 'Insufficient history'
            when revenue_change > 0 then 'Growing'
            when revenue_change = 0 then 'Stable'
            when revenue_change < 0 then 'Declining'
            else 'Unknown'
        end as classification
    from revenue_change_tbl
),
grain_test_tbl as (
    select
        customer_id,
        reporting_month,
        count(*) as row_count
    from classification_tbl
    group by customer_id,
            reporting_month
    having count(*) > 1
),
--tested and passed after designing phase
revenue_tot_validation as (
    select
        sum(customer_monthly_revenue) over (
            partition by reporting_month) as monthly_customer_revenue_tot,
        company_monthly_revenue,
        sum(customer_monthly_revenue) over (
            partition by reporting_month) =
                company_monthly_revenue as revenue_tot_validation_check
    from classification_tbl
)
select
    customer_id,
    reporting_month,
    customer_monthly_revenue,
    company_monthly_revenue,
    round(revenue_contribution_pct, 2) as revenue_contribution_pct,
    ranking,
    previous_customer_revenue,
    revenue_change,
    round(revenue_change_pct, 2) as revenue_change_pct,
    classification
from classification_tbl
order by customer_id,
        reporting_month
