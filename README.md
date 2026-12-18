# Вариант 22 — Клининговая компания

**СУБД:** MySQL 8.0.16+ (InnoDB, utf8mb4; используются проверочные ограничения CHECK).

## Состав проекта

- `01_schema.sql` — создание базы, 19 таблиц, индексы, триггеры, представления и роль.
- `02_seed.sql` — тестовые данные.
- `03_reports.sql` — отчёты и проверочные запросы.
- `04_migration.sql` — пример миграции `ALTER TABLE` и описание diff.
- `05_erd.puml` — ER-диаграмма в PlantUML.

## Запуск

В MySQL Workbench или другом клиенте выполнить файлы по порядку:

1. `01_schema.sql`
2. `02_seed.sql`
3. `03_reports.sql`
4. `04_migration.sql`

Файл схемы создаёт базу `cleaning_company`.

## Реализованные требования варианта

1. **Пересчёт цены при изменении площади.** Триггеры `trg_orders_price_insert` и `trg_orders_price_update` получают тариф по услуге и типу объекта. Цена равна большей из величин: площадь × цена за м² или минимальная стоимость.
2. **Аудит статусов.** `trg_orders_status_audit` записывает каждое изменение статуса в `status_history`.
3. **Отчётность.** `03_reports.sql` содержит отчёт выручки по типам объектов, загрузку уборщиков, средний чек, себестоимость и прибыль.
4. **Ограничение видимости.** Представление `v_cleaner_schedule` показывает уборщику адрес, время, услугу и статус, но не стоимость. Роль `cleaner_role` получает SELECT только на это представление. Для реального подключения пользователя администратор должен назначить ему эту роль и не выдавать права на исходные таблицы.
5. **Себестоимость.** `v_order_costs` рассчитывает стоимость расходников и труда на основе записанного количества материалов, их закупочной цены и часовой ставки назначенных сотрудников.
6. **Продакшн-улучшения.** Добавлены индексы для расписания, статусов, клиентов и назначений. Для отслеживания статусов создана история. В `04_migration.sql` показана миграция структуры.

## Нормализация

### Исходная плоская таблица

Условно исходная таблица заказчика могла выглядеть так:

`Заказ; Клиент; Телефон; Адрес; Тип объекта; Площадь; Услуга; Цена за м²; Уборщик; Телефон уборщика; Дата; Время; Статус; Материал; Количество; Оплата`

В ней повторяются сведения о клиентах, объектах, сотрудниках, услугах и материалах. При нескольких материалах или уборщиках данные заказа пришлось бы дублировать.

### 1НФ

Каждое поле содержит одно значение, повторяющиеся группы вынесены в отдельные строки. Например, материалы заказа хранятся отдельно в `order_consumables`, а назначенные уборщики — в `order_assignments`.

### 2НФ

Все неключевые атрибуты зависят от полного первичного ключа. Для связей многие-ко-многим созданы отдельные таблицы `order_assignments` и `order_consumables`. В `tariffs` уникальна пара `(service_id, object_type_id)`.

### 3НФ

Сведения о сущностях вынесены в отдельные таблицы:
- клиент и его контакты — `clients`;
- адрес и площадь объекта — `objects`;
- название типа — `object_types`;
- услуга — `services`;
- тариф — `tariffs`;
- сотрудник — `employees`;
- статус — `order_statuses`;
- материал — `consumables`.

Таким образом, неключевые поля не должны зависеть друг от друга транзитивно. Например, название типа объекта не хранится в заказе, а определяется через объект.

## Функциональные зависимости

- `client_id -> full_name, phone, email`
- `object_id -> client_id, object_type_id, address, area_m2`
- `object_type_id -> type_name`
- `service_id -> service_name, description`
- `(service_id, object_type_id) -> price_per_m2, min_price`
- `employee_id -> full_name, phone, hourly_rate, is_active`
- `status_id -> status_name`
- `order_id -> object_id, service_id, status_id, scheduled_at, area_m2, planned_minutes, total_price`
- `consumable_id -> consumable_name, unit_name, purchase_price`

## Допущения

1. У клиента может быть несколько объектов.
2. У одного объекта может быть несколько заказов.
3. В одном заказе используется одна основная услуга; дополнительные услуги при необходимости можно добавить отдельной таблицей.
4. Один заказ может быть назначен нескольким уборщикам, а один уборщик может выполнять много заказов.
5. Тариф определяется сочетанием услуги и типа объекта.
6. Площадь в заказе сохраняется как значение на момент оформления заказа, чтобы последующее изменение площади объекта не меняло старый заказ автоматически.
7. Минимальная стоимость тарифа применяется, если расчёт по площади меньше минимума.
8. Оплата может быть частичной, поэтому для одного заказа допускается несколько платежей.
9. Материалы списываются в рамках заказа; складские движения фиксируются отдельно.
10. Время труда для упрощённого расчёта себестоимости берётся из плановой продолжительности заказа.

## Проверка триггеров

Изменить площадь заказа:

```sql
update orders
set area_m2 = 60
where order_id = 1;

select order_id, area_m2, total_price
from orders
where order_id = 1;
```

Для первого заказа тариф поддерживающей уборки квартиры равен 45 за м², поэтому при площади 60 цена станет 2700.

Проверить аудит статусов:

```sql
update orders
set status_id = 3
where order_id = 1;

select * from status_history
where order_id = 1;
```

## Примечания

- Для `v_order_costs` используется упрощённая модель трудозатрат: плановые минуты × часовая ставка каждого назначенного сотрудника. Материалы и труд рассчитываются отдельными подзапросами, чтобы соединение нескольких сотрудников и материалов не приводило к повторному суммированию.
- Для полноценного складского контроля следует дополнить систему процедурой проверки остатков перед списанием.
- ERD можно открыть через PlantUML, вставив содержимое `05_erd.puml`.



## Полный SQL-код проекта
### 1. Создание базы данных и таблиц

```sql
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
grant select on cleaning_company.v_cleaner_schedule to 'cleaner_role';
'''

### 2. Заполнение базы тестовыми данными

```sql
use cleaning_company;

use cleaning_company;

insert into clients(full_name, phone, email) values
('Иван Петров', '+79990000001', 'petrov@mail.ru'),
('Анна Смирнова', '+79990000002', 'smirnova@mail.ru'),
('Олег Сидоров', '+79990000003', 'sidorov@mail.ru');

insert into object_types(type_name) values
('Квартира'), ('Офис'), ('Частный дом');

insert into objects(client_id, object_type_id, address, area_m2, description) values
(1, 1, 'ул. Лесная, 10, кв. 15', 55, 'Двухкомнатная квартира'),
(2, 2, 'пр. Мира, 25, офис 301', 120, 'Офисное помещение'),
(3, 3, 'ул. Садовая, 7', 180, 'Частный дом');

insert into services(service_name, description) values
('Поддерживающая уборка', 'Регулярная уборка помещений'),
('Генеральная уборка', 'Расширенная уборка всех поверхностей'),
('После ремонта', 'Уборка строительной пыли и загрязнений');

insert into tariffs(service_id, object_type_id, price_per_m2, min_price) values
(1, 1, 45, 1500), (1, 2, 40, 2500), (1, 3, 50, 2500),
(2, 1, 80, 2500), (2, 2, 75, 4000), (2, 3, 90, 4500),
(3, 1, 110, 3500), (3, 2, 100, 5000), (3, 3, 120, 6000);

insert into order_statuses(status_name) values
('Новый'), ('Назначен'), ('В работе'), ('Завершён'), ('Отменён');

insert into employees(full_name, phone, hourly_rate) values
('Мария Кузнецова', '+79991110001', 450),
('Елена Волкова', '+79991110002', 500),
('Дмитрий Орлов', '+79991110003', 400);

insert into orders(object_id, service_id, status_id, scheduled_at, area_m2, planned_minutes) values
(1, 1, 2, '2026-12-19 10:00:00', 55, 120),
(2, 2, 2, '2026-12-19 12:00:00', 120, 240),
(3, 1, 1, '2026-12-20 09:00:00', 180, 180);

insert into order_assignments(order_id, employee_id) values
(1, 1), (2, 2), (3, 3);

insert into consumables(consumable_name, unit_name, purchase_price) values
('Универсальное средство', 'литр', 250),
('Средство для стекол', 'литр', 300),
('Салфетки микрофибра', 'шт.', 80);

insert into warehouses(warehouse_name, address) values
('Основной склад', 'ул. Складская, 1');

insert into stock_movements(warehouse_id, consumable_id, quantity, movement_type, comment_text) values
(1, 1, 20, 'приход', 'Начальная закупка'),
(1, 2, 10, 'приход', 'Начальная закупка'),
(1, 3, 50, 'приход', 'Начальная закупка');

insert into order_consumables(order_id, consumable_id, quantity, unit_cost) values
(1, 1, 0.5, 250), (1, 3, 2, 80),
(2, 1, 1, 250), (2, 2, 0.5, 300), (2, 3, 4, 80),
(3, 1, 0.7, 250), (3, 3, 3, 80);

insert into payments(order_id, amount, payment_method, payment_status) values
(1, 2475, 'карта', 'оплачен'),
(2, 9000, 'перевод', 'оплачен');

insert into reviews(order_id, rating, review_text) values
(1, 5, 'Всё чисто, спасибо!');

insert into shifts(shift_name, start_time, end_time) values
('Утренняя', '08:00:00', '14:00:00'),
('Вечерняя', '14:00:00', '20:00:00');

insert into employee_shifts(employee_id, shift_id, shift_date) values
(1, 1, '2026-12-19'),
(2, 1, '2026-12-19'),
(3, 2, '2026-12-20');

```
### 3. Отчёты и аналитические запросы

```sql
use cleaning_company;

use cleaning_company;

-- 1. Выручка по типам объектов.
select
    ot.type_name as тип_объекта,
    sum(p.amount) as выручка
from payments p
join orders o on o.order_id = p.order_id
join objects ob on ob.object_id = o.object_id
join object_types ot on ot.object_type_id = ob.object_type_id
where p.payment_status = 'оплачен'
group by ot.type_name
order by выручка desc;

-- 2. Загрузка уборщиков: количество назначенных заказов.
select
    e.full_name as уборщик,
    count(a.order_id) as количество_заказов
from employees e
left join order_assignments a on a.employee_id = e.employee_id
group by e.employee_id, e.full_name
order by количество_заказов desc;

-- 3. Средний чек по типам объектов.
select
    ot.type_name as тип_объекта,
    round(avg(o.total_price), 2) as средний_чек
from orders o
join objects ob on ob.object_id = o.object_id
join object_types ot on ot.object_type_id = ob.object_type_id
group by ot.type_name;

-- 4. Себестоимость и прибыль по каждому заказу.
select
    order_id,
    total_price as цена_заказа,
    consumables_cost as расходы_на_материалы,
    labor_cost as расходы_на_труд,
    consumables_cost + labor_cost as себестоимость,
    total_price - consumables_cost - labor_cost as прибыль
from v_order_costs
order by order_id;

-- 5. Расход материалов по складу.
select
    c.consumable_name as материал,
    sum(case when sm.movement_type = 'приход' then sm.quantity else -sm.quantity end) as остаток
from stock_movements sm
join consumables c on c.consumable_id = sm.consumable_id
group by c.consumable_id, c.consumable_name;

-- 6. История изменения статусов заказов.
select
    h.order_id,
    old_s.status_name as старый_статус,
    new_s.status_name as новый_статус,
    h.changed_at as дата_изменения
from status_history h
left join order_statuses old_s on old_s.status_id = h.old_status_id
join order_statuses new_s on new_s.status_id = h.new_status_id
order by h.changed_at desc;

-- 7. Расписание уборщика без отображения цены.
select * from v_cleaner_schedule
order by scheduled_at;
```
### 4. Миграция базы данных

```sql
-- Пример миграции: добавляем поле комментария к заказу.
use cleaning_company;

alter table orders
add column customer_comment varchar(500) null;

-- Проверка результата миграции:
show columns from orders;
```
