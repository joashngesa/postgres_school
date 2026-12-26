/*
Drill 05: Supplier reporting timeliness

Suppliers are required to submit monthly performance reports after the
reporting period has ended.

For example, a performance record representing June should be submitted
by July 5.

The score measures operational performance, while the submission date measures
reporting compliance.

A supplier can perform exceptionally well operationally while submitting reports
late.
*/

        select
            record_id,
            count(*) as tot
        from raw.supplier_monthly_performance
        group by record_id
        having count(*) > 1;

create temp table supplier_reports as
with deadline_calc as (
    select
        record_id,
        supplier_id,
        reporting_month,
        reporting_month + interval '1 month + 4 days' as deadline,
        performance_score,
        recorded_at
    from raw.supplier_monthly_performance
),
days_calcs as (
    select
        record_id,
        supplier_id,
        performance_score,
        reporting_month,
        recorded_at as actual_submission_date,
        deadline,
        recorded_at - deadline as days_relativeto_deadline,
        case
            when recorded_at > deadline then
                recorded_at - deadline
            else '0'
        end as days_late
    from deadline_calc
),
final_report as (
    select
        record_id,
        supplier_id,
        performance_score,
        reporting_month,
        actual_submission_date,
        deadline,
        days_relativeto_deadline,
        days_late,
        case
            when actual_submission_date <= deadline then 'Early'
            when actual_submission_date = deadline then 'On time'
            when actual_submission_date > deadline then 'Late'
            else 'Unknown'
        end as classification
    from days_calcs
)
select * from final_report;


--First report
select * from supplier_reports;


--Second report
select
    supplier_id,
    classification,
    avg(days_late) as avg_late_days
from supplier_reports
group by supplier_id,
        classification
        ;
