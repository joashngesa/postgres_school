CREATE TABLE IF NOT EXISTS ranking_lab.fleet_delivery_performance_history (
    driver_id TEXT NOT NULL,
    depot TEXT,
    reporting_month DATE NOT NULL,
    completed_deliveries INTEGER,
    on_time_pct NUMERIC(5,2),
    avg_delay_minutes NUMERIC(10,2),

    CONSTRAINT fleet_history_pk
        PRIMARY KEY (driver_id, reporting_month)
);


INSERT INTO ranking_lab.fleet_delivery_performance_history (
    driver_id,
    depot,
    reporting_month,
    completed_deliveries,
    on_time_pct,
    avg_delay_minutes
)
SELECT
    f.driver_id,
    f.depot,

    (
        DATE '2026-07-01'
        + (g.month_number - 1) * INTERVAL '1 month'
    )::DATE AS reporting_month,

    GREATEST(
        0,
        f.completed_deliveries
        + (g.month_number - 4) * 3
    ) AS completed_deliveries,

    ROUND(
        GREATEST(
            0,
            LEAST(
                100,
                f.on_time_pct
                + (g.month_number - 4) * 1.25
            )
        ),
        2
    ) AS on_time_pct,

    ROUND(
        GREATEST(
            0,
            f.avg_delay_minutes
            + (4 - g.month_number) * 1.50
        ),
        2
    ) AS avg_delay_minutes

FROM ranking_lab.fleet_delivery_performance AS f

CROSS JOIN GENERATE_SERIES(1, 4)
    AS g(month_number)

ON CONFLICT (driver_id, reporting_month)
DO NOTHING;


--Validate the dataset
--1. Row count
select
    count(*) as row_count,
    count(distinct driver_id) as driver_count,
    count(distinct reporting_month) as months_count
from ranking_lab.fleet_delivery_performance_history;

--2. Duplicate count
select
    driver_id,
    reporting_month,
    count(*) as row_count
from ranking_lab.fleet_delivery_performance_history
group by driver_id,
        reporting_month
having count(*) > 1;

--3. Historical coverage
select
    driver_id,
    count(*) as row_count,
    min(reporting_month) as earliest_month,
    max(reporting_month) as latest_month
from ranking_lab.fleet_delivery_performance_history
group by driver_id;

--4. Inspect the actual records
select *
from ranking_lab.fleet_delivery_performance_history
order by depot,
        driver_id,
        reporting_month
        ;
