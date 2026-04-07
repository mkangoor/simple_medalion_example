create schema if not exists gold;

--------------------------------
-- gold.fct_pack_transactions --
--------------------------------

-- 1st run; process everything
create table if not exists gold.fct_pack_transactions as (
    -- capture box close events
    with pkoclose_events as (
        select
            warehouse_id,
            user_id,
            order_number,
            transaction_timestamp::timestamp as box_end_time,
            article,
            quantity,
            order_channel,
            order_type,
            order_type_category,
            order_category,
            device_code,
            gift_flag,
            date
        from silver.transactions
        where action_code = 'PKOCLOSE'
    ),
    -- calculate actual time
    box_actuals as (
        select
            warehouse_id,
            user_id,
            order_number,
            box_end_time,
            date,
            lag(box_end_time) over (partition by user_id order by box_end_time) as prev_end_time,
            max(order_channel) as order_channel,
            max(order_type) as order_type,
            max(order_type_category) as order_type_category,
            max(order_category) as order_category,
            max(device_code) as device_code,
            max(gift_flag) as gift_flag,
            sum(quantity) as quantity
        from pkoclose_events
        group by 
            1, 
            2, 
            3, 
            4,
            5
    ),
    box_actuals_calc as (
        select
            warehouse_id,
            user_id,
            order_number,
            box_end_time,
            extract(epoch from (box_end_time - coalesce(prev_end_time, date_trunc('hour', box_end_time)))) as box_actual_seconds,
            order_channel,
            order_type,
            order_type_category,
            order_category,
            device_code,
            gift_flag,
            quantity,
            date
        from box_actuals
    ),
    -- get basic packing time
    default_pck_time as (
        select 
            median(standard_time) as median_pck_time, 
            sum(case when department like 'basic%' then standard_time else 0 end) as box_overhead_time
        from silver.pck_time_standards
        where ingestion_date = (select max(ingestion_date) from silver.pck_time_standards)
    ),
    -- calculate target time
    item_targets as (
        select
            p.order_number,
            p.box_end_time,
            p.quantity,
            c.standard_time,
        from pkoclose_events p
        left join silver.article_master b on p.article = b.material
        left join silver.pck_time_standards c on b.department = c.department
    ),
    box_targets_calc as (
        select
            t.order_number,
            t.box_end_time,
            sum(coalesce(t.standard_time, d.median_pck_time) * t.quantity) + max(d.box_overhead_time) as box_target_seconds
        from item_targets t
        cross join default_pck_time d
        group by t.order_number, t.box_end_time
    )
    -- final table
    select
        a.warehouse_id,
        a.user_id,
        a.order_number,
        a.box_end_time,
        a.order_channel,
        a.order_type,
        a.order_type_category,
        a.order_category,
        case 
            when a.order_category like 'eComm%' then 'E-Commerce'
            when a.order_category like 'Order Delivery%' then 'Retail'
            else 'Unknown'
        end as channel_group,
       case 
            when a.order_category like '%USA%' then 'US'
            when a.order_category like '%Canada%' then 'CA'
            else 'Other'
        end as delivery_country,
        case
            when a.quantity = 1 then 'Singles' else 'Multis' 
        end as quanity_group,
        a.device_code,
        a.gift_flag,
        t.box_target_seconds,
        a.box_actual_seconds,
        a.quantity,
        a.date
    from box_actuals_calc a
    join box_targets_calc t 
      on a.order_number = t.order_number 
      and a.box_end_time = t.box_end_time
    order by a.date desc
);

-- futher runs; ensure we process only the latest date available
begin transaction;
delete from gold.fct_pack_transactions
where date = (select max(date) from silver.transactions);
insert into gold.fct_pack_transactions
    -- capture box close events
    with pkoclose_events as (
        select
            warehouse_id,
            user_id,
            order_number,
            transaction_timestamp::timestamp as box_end_time,
            article,
            quantity,
            order_channel,
            order_type,
            order_type_category,
            order_category,
            device_code,
            gift_flag,
            date
        from silver.transactions
        where action_code = 'PKOCLOSE'
        -- delete + insert
        and date = (select max(date) from silver.transactions)
    ),
    -- calculate actual time
    box_actuals as (
        select
            warehouse_id,
            user_id,
            order_number,
            box_end_time,
            date,
            lag(box_end_time) over (partition by user_id order by box_end_time) as prev_end_time,
            max(order_channel) as order_channel,
            max(order_type) as order_type,
            max(order_type_category) as order_type_category,
            max(order_category) as order_category,
            max(device_code) as device_code,
            max(gift_flag) as gift_flag,
            sum(quantity) as quantity
        from pkoclose_events
        group by 
            1, 
            2, 
            3, 
            4,
            5
    ),
    box_actuals_calc as (
        select
            warehouse_id,
            user_id,
            order_number,
            box_end_time,
            extract(epoch from (box_end_time - coalesce(prev_end_time, date_trunc('hour', box_end_time)))) as box_actual_seconds,
            order_channel,
            order_type,
            order_type_category,
            order_category,
            device_code,
            gift_flag,
            quantity,
            date
        from box_actuals
    ),
    -- get basic packing time
    default_pck_time as (
        select 
            median(standard_time) as median_pck_time, 
            sum(case when department like 'basic%' then standard_time else 0 end) as box_overhead_time
        from silver.pck_time_standards
    ),
    -- calculate target time
    item_targets as (
        select
            p.order_number,
            p.box_end_time,
            p.quantity,
            c.standard_time,
        from pkoclose_events p
        left join silver.article_master b on p.article = b.material
        left join silver.pck_time_standards c on b.department = c.department
    ),
    box_targets_calc as (
        select
            t.order_number,
            t.box_end_time,
            sum(coalesce(t.standard_time, d.median_pck_time) * t.quantity) + max(d.box_overhead_time) as box_target_seconds
        from item_targets t
        cross join default_pck_time d
        group by t.order_number, t.box_end_time
    )
    -- final table
    select
        a.warehouse_id,
        a.user_id,
        a.order_number,
        a.box_end_time,
        a.order_channel,
        a.order_type,
        a.order_type_category,
        a.order_category,
        case 
            when a.order_category like 'eComm%' then 'E-Commerce'
            when a.order_category like 'Order Delivery%' then 'Retail'
            else 'Unknown'
        end as channel_group,
       case 
            when a.order_category like '%USA%' then 'US'
            when a.order_category like '%Canada%' then 'CA'
            else 'Other'
        end as delivery_country,
        case
            when a.quantity = 1 then 'Singles' else 'Multis' 
        end as quanity_group,
        a.device_code,
        a.gift_flag,
        t.box_target_seconds,
        a.box_actual_seconds,
        a.quantity,
        a.date
    from box_actuals_calc a
    join box_targets_calc t 
      on a.order_number = t.order_number 
      and a.box_end_time = t.box_end_time
    order by a.date desc;
commit;

-----------------
-- gold.dc_kpi --
-----------------

-- 1st run; process everything
create table if not exists gold.dc_kpi as (
    select
        'worker_packing' as kpi_name,
        warehouse_id,
        user_id,
        date,
        round(sum(box_target_seconds) / 60 / 60, 2) as target_time_hours,
        round(sum(box_actual_seconds) / 60 / 60, 2) as actual_time_hours,
        round((sum(box_target_seconds) / nullif(sum(box_actual_seconds), 0)), 2) as kpi_value
    from gold.fct_pack_transactions
    group by 
        1, 
        2, 
        3,
        4
    order by kpi_name, kpi_value desc
);

-- futher runs; ensure we process only the latest date available
begin transaction;
delete from gold.dc_kpi
where date = (select max(date) from gold.fct_pack_transactions);
insert into gold.dc_kpi
    select
        'worker_packing' as kpi_name,
        warehouse_id,
        user_id,
        date,
        round(sum(box_target_seconds) / 60 / 60, 2) as target_time_hours,
        round(sum(box_actual_seconds) / 60 / 60, 2) as actual_time_hours,
        round((sum(box_target_seconds) / nullif(sum(box_actual_seconds), 0)), 2) as kpi_value
    from gold.fct_pack_transactions
    group by 
        1, 
        2, 
        3,
        4
    order by kpi_name, kpi_value desc;
commit;
