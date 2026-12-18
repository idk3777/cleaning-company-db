-- Пример миграции: добавляем поле комментария к заказу.
-- Выполняется после 01_schema.sql и показывает изменение структуры.
use cleaning_company;

alter table orders
add column customer_comment varchar(500) null;

-- Проверка результата миграции:
show columns from orders;

-- Diff:
-- БЫЛО: в таблице orders отсутствовал столбец customer_comment.
-- СТАЛО: добавлен customer_comment varchar(500) для пожеланий клиента.
