-- Вариант 22. Клининговая компания
-- СУБД: MySQL 8.0+
-- Запускать первым. Скрипт создаёт новую базу cleaning_company.

create database if not exists cleaning_company
  character set utf8mb4 collate utf8mb4_unicode_ci;
use cleaning_company;

create table clients (
    client_id int primary key auto_increment,
    full_name varchar(150) not null,
    phone varchar(30) not null,
    email varchar(120),
    created_at datetime not null default current_timestamp,
    unique (phone)
);

create table object_types (
    object_type_id int primary key auto_increment,
    type_name varchar(60) not null unique
);

create table objects (
    object_id int primary key auto_increment,
    client_id int not null,
    object_type_id int not null,
    address varchar(255) not null,
    area_m2 decimal(8,2) not null,
    description varchar(255),
    foreign key (client_id) references clients(client_id),
    foreign key (object_type_id) references object_types(object_type_id),
    check (area_m2 > 0)
);

create table services (
    service_id int primary key auto_increment,
    service_name varchar(100) not null unique,
    description varchar(255)
);

-- Цена зависит от услуги и типа объекта.
create table tariffs (
    tariff_id int primary key auto_increment,
    service_id int not null,
    object_type_id int not null,
    price_per_m2 decimal(10,2) not null,
    min_price decimal(10,2) not null default 0,
    unique (service_id, object_type_id),
    foreign key (service_id) references services(service_id),
    foreign key (object_type_id) references object_types(object_type_id),
    check (price_per_m2 >= 0),
    check (min_price >= 0)
);

create table order_statuses (
    status_id int primary key auto_increment,
    status_name varchar(40) not null unique
);

create table employees (
    employee_id int primary key auto_increment,
    full_name varchar(150) not null,
    phone varchar(30) not null unique,
    hourly_rate decimal(10,2) not null,
    is_active boolean not null default true,
    check (hourly_rate >= 0)
);

create table orders (
    order_id int primary key auto_increment,
    object_id int not null,
    service_id int not null,
    status_id int not null,
    scheduled_at datetime not null,
    area_m2 decimal(8,2) not null,
    planned_minutes int not null default 60,
    total_price decimal(12,2) not null default 0,
    created_at datetime not null default current_timestamp,
    foreign key (object_id) references objects(object_id),
    foreign key (service_id) references services(service_id),
    foreign key (status_id) references order_statuses(status_id),
    check (area_m2 > 0),
    check (planned_minutes > 0),
    check (total_price >= 0)
);

create table order_assignments (
    assignment_id int primary key auto_increment,
    order_id int not null,
    employee_id int not null,
    assigned_at datetime not null default current_timestamp,
    unique (order_id, employee_id),
    foreign key (order_id) references orders(order_id),
    foreign key (employee_id) references employees(employee_id)
);

create table status_history (
    history_id int primary key auto_increment,
    order_id int not null,
    old_status_id int,
    new_status_id int not null,
    changed_at datetime not null default current_timestamp,
    foreign key (order_id) references orders(order_id),
    foreign key (old_status_id) references order_statuses(status_id),
    foreign key (new_status_id) references order_statuses(status_id)
);

create table consumables (
    consumable_id int primary key auto_increment,
    consumable_name varchar(100) not null unique,
    unit_name varchar(20) not null,
    purchase_price decimal(10,2) not null,
    check (purchase_price >= 0)
);

create table warehouses (
    warehouse_id int primary key auto_increment,
    warehouse_name varchar(100) not null,
    address varchar(255) not null
);

create table stock_movements (
    movement_id int primary key auto_increment,
    warehouse_id int not null,
    consumable_id int not null,
    quantity decimal(10,2) not null,
    movement_type enum('приход','расход') not null,
    moved_at datetime not null default current_timestamp,
    comment_text varchar(255),
    foreign key (warehouse_id) references warehouses(warehouse_id),
    foreign key (consumable_id) references consumables(consumable_id),
    check (quantity > 0)
);

create table order_consumables (
    order_consumable_id int primary key auto_increment,
    order_id int not null,
    consumable_id int not null,
    quantity decimal(10,2) not null,
    unit_cost decimal(10,2) not null,
    foreign key (order_id) references orders(order_id),
    foreign key (consumable_id) references consumables(consumable_id),
    check (quantity > 0),
    check (unit_cost >= 0)
);

create table payments (
    payment_id int primary key auto_increment,
    order_id int not null,
    amount decimal(12,2) not null,
    payment_date datetime not null default current_timestamp,
    payment_method enum('наличные','карта','перевод') not null,
    payment_status enum('ожидает','оплачен','возврат') not null default 'оплачен',
    foreign key (order_id) references orders(order_id),
    check (amount > 0)
);

create table reviews (
    review_id int primary key auto_increment,
    order_id int not null unique,
    rating int not null,
    review_text varchar(1000),
    created_at datetime not null default current_timestamp,
    foreign key (order_id) references orders(order_id),
    check (rating between 1 and 5)
);

create table shifts (
    shift_id int primary key auto_increment,
    shift_name varchar(60) not null,
    start_time time not null,
    end_time time not null
);

create table employee_shifts (
    employee_shift_id int primary key auto_increment,
    employee_id int not null,
    shift_id int not null,
    shift_date date not null,
    unique (employee_id, shift_id, shift_date),
    foreign key (employee_id) references employees(employee_id),
    foreign key (shift_id) references shifts(shift_id)
);

-- Индексы для частых фильтров и поиска.
create index idx_orders_schedule on orders(scheduled_at);
create index idx_orders_status on orders(status_id);
create index idx_objects_client on objects(client_id);
create index idx_assignments_employee on order_assignments(employee_id);
create index idx_status_history_order_date on status_history(order_id, changed_at);

delimiter //

create trigger trg_orders_price_insert
before insert on orders
for each row
begin
    declare v_type_id int;
    declare v_rate decimal(10,2);
    declare v_min decimal(10,2);

    select object_type_id into v_type_id
    from objects where object_id = new.object_id;

    select price_per_m2, min_price into v_rate, v_min
    from tariffs
    where service_id = new.service_id and object_type_id = v_type_id;

    set new.total_price = greatest(new.area_m2 * v_rate, v_min);
end//

create trigger trg_orders_price_update
before update on orders
for each row
begin
    declare v_type_id int;
    declare v_rate decimal(10,2);
    declare v_min decimal(10,2);

    select object_type_id into v_type_id
    from objects where object_id = new.object_id;

    select price_per_m2, min_price into v_rate, v_min
    from tariffs
    where service_id = new.service_id and object_type_id = v_type_id;

    set new.total_price = greatest(new.area_m2 * v_rate, v_min);
end//

create trigger trg_orders_status_audit
after update on orders
for each row
begin
    if old.status_id <> new.status_id then
        insert into status_history(order_id, old_status_id, new_status_id)
        values(new.order_id, old.status_id, new.status_id);
    end if;
end//

delimiter ;

-- Представление для уборщика: только адрес и время, без стоимости.
create or replace view v_cleaner_schedule as
select
    e.employee_id,
    e.full_name as cleaner_name,
    o.order_id,
    ob.address,
    o.scheduled_at,
    s.service_name,
    st.status_name
from order_assignments a
join employees e on e.employee_id = a.employee_id
join orders o on o.order_id = a.order_id
join objects ob on ob.object_id = o.object_id
join services s on s.service_id = o.service_id
join order_statuses st on st.status_id = o.status_id;

-- Представление отчёта по себестоимости заказа.
create or replace view v_order_costs as
select
    o.order_id,
    o.total_price,
    coalesce(sum(oc.quantity * oc.unit_cost), 0) as consumables_cost,
    o.planned_minutes,
    coalesce(sum(distinct e.hourly_rate * o.planned_minutes / 60), 0) as labor_cost
from orders o
left join order_consumables oc on oc.order_id = o.order_id
left join order_assignments a on a.order_id = o.order_id
left join employees e on e.employee_id = a.employee_id
group by o.order_id, o.total_price, o.planned_minutes;

-- Роль уборщика. Ей предоставляется доступ только к безопасному представлению.
create role if not exists 'cleaner_role';
grant select on cleaning_company.v_cleaner_schedule to 'cleaner_role';
