-- function
create or replace macro replace_value(col, val, comp) as 
case 
    when col = comp then val else col 
end;

create schema if not exists silver;

create table if not exists silver.pck_time_standards(
    department varchar primary key,
    standard_time double,
    ingestion_date date
);

create table if not exists silver.article_master(
    material integer primary key,
    department varchar
);

create table if not exists silver.transactions(
    transaction_id varchar primary key,
    warehouse_id varchar,
    transaction_timestamp timestamp,
    date date,
    hour integer,
    order_type varchar,
    order_type_category varchar,
    order_channel varchar,
    user_id varchar,
    action_code varchar,
    order_number integer,
    order_line_item integer,
    article integer,
    device_code varchar,
    ship_line_id varchar,
    gift_flag integer,
    from_area_code varchar,
    to_area_code varchar,
    from_storage_location varchar,
    to_storage_location varchar,
    order_category varchar,
    inventory_detail_number varchar,
    quantity integer
);

-- merge & normalize
merge into silver.transactions as t
using bronze.transactions s
on t.transaction_id = s.transaction_id
when matched then update
    set 
        warehouse_id = s.warehouse_id,
        transaction_timestamp = s.transaction_timestamp,
        date = s.date,
        hour = s.hour,
        order_type = s.order_type,
        order_type_category = s.order_type_category,
        order_channel = s.order_channel,
        user_id = s.user_id,
        action_code = s.action_code,
        order_number = s.order_number,
        order_line_item = s.order_line_item,
        article = s.article,
        device_code = s.device_code,
        ship_line_id = s.ship_line_id,
        gift_flag = s.gift_flag,
        from_area_code = replace_value(s.from_area_code, 'Undefined', '?'),
        to_area_code = replace_value(s.to_area_code, 'Undefined', '?'),
        from_storage_location = replace_value(s.from_storage_location, 'Undefined', '?'),
        to_storage_location = replace_value(s.to_storage_location, 'Undefined', '?'),
        order_category = s.order_category,
        inventory_detail_number = s.inventory_detail_number,
        quantity = s.quantity
when not matched then
    insert (
        transaction_id,
        warehouse_id,
        transaction_timestamp,
        date,
        hour,
        order_type,
        order_type_category,
        order_channel,
        user_id,
        action_code,
        order_number,
        order_line_item,
        article,
        device_code,
        ship_line_id,
        gift_flag,
        from_area_code,
        to_area_code,
        from_storage_location,
        to_storage_location,
        order_category,
        inventory_detail_number,
        quantity
    ) values (
        s.transaction_id,
        s.warehouse_id,
        s.transaction_timestamp,
        s.date,
        s.hour,
        s.order_type,
        s.order_type_category,
        s.order_channel,
        s.user_id,
        s.action_code,
        s.order_number,
        s.order_line_item,
        s.article,
        s.device_code,
        s.ship_line_id,
        s.gift_flag,
        replace_value(s.from_area_code, 'Undefined', '?'),
        replace_value(s.to_area_code, 'Undefined', '?'),
        replace_value(s.from_storage_location, 'Undefined', '?'),
        replace_value(s.to_storage_location, 'Undefined', '?'),
        s.order_category,
        s.inventory_detail_number,
        s.quantity
    );

-- merge & normilize
merge into silver.article_master t
using bronze.article_master s
on t.material = s.material
when matched then update
    set material = s.material, department = lower(regexp_replace(s.department, '-', ''))
when not matched then
    insert(material, department)
    values(
        s.material,
        lower(regexp_replace(s.department, '-', ''))
    );

-- unpivot & normilize
insert into silver.pck_time_standards
with std_time as (
    select
    *
    from bronze.pck_time_standards 
    unpivot(
        standard_time 
        for operation in (columns(* exclude (ingestion_date)))
    )
)
select
    lower(
        regexp_replace(
            split_part(operation, '_', 1), '-', ''
        )
    ) as department,
    standard_time,
    ingestion_date
from
    std_time
order by ingestion_date desc;