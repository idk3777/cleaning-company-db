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
