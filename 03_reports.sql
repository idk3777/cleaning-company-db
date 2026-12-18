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
