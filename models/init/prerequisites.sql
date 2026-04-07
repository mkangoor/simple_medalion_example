.mode column
.width 30 50 12 12

install excel;
load excel;

create schema if not exists landing_zone;
use landing_zone;

-- load as-is
create table transactions as
select * from read_xlsx('./seeds/input_data.xlsx', sheet = 'Transactions', ignore_errors = true);

create table article_master as
select * from read_xlsx('./seeds/input_data.xlsx', sheet = 'Article Master');

create table pck_time_standards as
select * from read_xlsx('./seeds/input_data.xlsx', sheet = 'Packing Time Standards');