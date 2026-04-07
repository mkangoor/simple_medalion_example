create schema if not exists bronze;

create table if not exists bronze.transactions(
    transaction_id varchar,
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

create table if not exists bronze.article_master(
    material double,
    department varchar
);

create table if not exists bronze.pck_time_standards(
    basicmove_standard double,
    basicproc_standard double,
    basicscan_standard double,
    basicwrap_standard double,
    basicpack_standard double,
    belt_standard double,
    blouse_standard double,
    coat_standard double,
    dress_standard double,
    footwear_standard double,
    headwear_standard double,
    hosiery_standard double,
    jacket_standard double,
    neckwear_standard double,
    pant_standard double,
    skirt_standard double,
    sweater_standard double,
    tshirt_standard double,
    underwear_standard double,
    bag_standard double,
    giftitem_standard double,
    handwear_standard double,
    smallgood_standard double,
    jewelry_standard double,
    swimwear_standard double,
    ingestion_date date
);

-- ingest data as-is
-- trx
insert into bronze.transactions
select
    *
from landing_zone.transactions;

-- articles
insert into bronze.article_master
select
    *
from landing_zone.article_master;

-- packing time
insert into bronze.pck_time_standards
select
    *,
    cast(now()::date as date) as ingestion_date
from landing_zone.pck_time_standards