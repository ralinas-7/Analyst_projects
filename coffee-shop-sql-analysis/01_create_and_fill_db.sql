TRUNCATE TABLE order_item, orders CASCADE;
DELETE FROM client WHERE client_id <= 500;
TRUNCATE TABLE shift CASCADE;

-- 200 смен 
INSERT INTO shift (shift_id, shift_date, start_time, end_time)
SELECT 
    g AS shift_id,
    '2022-01-01'::date + ((g - 1) / 2) AS shift_date,
    CASE WHEN g % 2 = 1 THEN '08:00'::time ELSE '16:00'::time END AS start_time,
    CASE WHEN g % 2 = 1 THEN '16:00'::time ELSE '23:00'::time END AS end_time
FROM generate_series(1, 200) AS g;

-- Проверяем результат (первые 6 смен)
SELECT * FROM shift ORDER BY shift_id LIMIT 6;

INSERT INTO client (client_id, first_name, last_name, phone, email, registration_date, bonus_points)
SELECT 
    g AS client_id,
    (ARRAY['Анна', 'Иван', 'Мария', 'Алексей', 'Елена'])[1 + floor(random() * 5)::int] AS first_name,
    (ARRAY['Иванов', 'Смирнова', 'Кузнецов', 'Попова', 'Соколов'])[1 + floor(random() * 5)::int] AS last_name,
    '+79' || floor(random() * 1000000000)::text AS phone,
    'user' || g || '@mail.ru' AS email,
    '2022-01-01'::date + (random() * 1000)::int AS registration_date,
    floor(random() * 500)::int AS bonus_points
FROM generate_series(1, 500) AS g;

CREATE OR REPLACE PROCEDURE generate_coffee_data(
    total_orders INT,
    p_start_id   INT DEFAULT 1
)
LANGUAGE plpgsql
AS $$
DECLARE
    i INT;
    v_order_id INT;
    v_client INT;
    v_employee INT;
    v_shift_id INT;
    v_dt TIMESTAMP;
    v_hour INT;
    v_month INT;
    v_drinks_count INT;
    v_drink INT;
    v_qty INT;
    v_price NUMERIC;
    v_total NUMERIC;
    j INT;
BEGIN
    FOR i IN 1..total_orders LOOP
        v_order_id := p_start_id + i - 1;

        SELECT client_id   INTO v_client   FROM client   ORDER BY random() LIMIT 1;
        SELECT employee_id INTO v_employee FROM employee ORDER BY random() LIMIT 1;
        SELECT shift_id    INTO v_shift_id FROM shift    ORDER BY random() LIMIT 1;

        v_month := CEIL(random()*12)::int;
        IF random() < 0.4 THEN 
            v_month := 6 + CEIL(random()*2)::int; 
        END IF;

        v_hour := 8 + floor(random()*15)::int;

        v_dt := make_date(2022 + floor(random()*3)::int, v_month, 1 + floor(random()*28)::int)
                + make_time(v_hour, floor(random()*60)::int, 0);

        v_total := 0;
        v_drinks_count := 1 + floor(random()*3)::int;

        INSERT INTO orders(order_id, order_datetime, total_amount, status,
                           payment_method, client_id, employee_id, shift_id)
        VALUES (v_order_id, v_dt, 0, 'issued',
                (ARRAY['card','cash','online'])[1+floor(random()*3)::int],
                v_client, v_employee, v_shift_id);

        FOR j IN 1..v_drinks_count LOOP
            IF v_month IN (6, 7, 8) AND random() < 0.7 THEN
                SELECT drink_id, price INTO v_drink, v_price
                FROM drink WHERE category_id = 4 ORDER BY random() LIMIT 1;
            ELSIF v_month IN (12, 1, 2) AND random() < 0.7 THEN
                SELECT drink_id, price INTO v_drink, v_price
                FROM drink WHERE category_id = 1 ORDER BY random() LIMIT 1;
            ELSIF v_hour < 12 THEN
                SELECT drink_id, price INTO v_drink, v_price
                FROM drink WHERE category_id = 1 ORDER BY random() LIMIT 1;
            ELSIF v_hour > 18 THEN
                SELECT drink_id, price INTO v_drink, v_price
                FROM drink WHERE category_id IN (2,3) ORDER BY random() LIMIT 1;
            ELSE
                SELECT drink_id, price INTO v_drink, v_price
                FROM drink ORDER BY random() LIMIT 1;
            END IF;

            v_qty := 1 + floor(random()*2)::int;

            INSERT INTO order_item(order_id, drink_id, quantity, price_at_moment)
            VALUES (v_order_id, v_drink, v_qty, v_price)
            ON CONFLICT (order_id, drink_id)
            DO UPDATE SET quantity = order_item.quantity + EXCLUDED.quantity;

            v_total := v_total + v_price * v_qty;
        END LOOP;

        UPDATE orders SET total_amount = v_total WHERE order_id = v_order_id;
    END LOOP;
END;
$$;

CALL generate_coffee_data(20000, 1);

SELECT COUNT(*) FROM orders;

-- Летом пьют холодное, зимой — горячий кофе
SELECT 
    CASE 
        WHEN EXTRACT(MONTH FROM o.order_datetime) IN (12, 1, 2) THEN '1. Зима'
        WHEN EXTRACT(MONTH FROM o.order_datetime) IN (3, 4, 5) THEN '2. Весна'
        WHEN EXTRACT(MONTH FROM o.order_datetime) IN (6, 7, 8) THEN '3. Лето'
        WHEN EXTRACT(MONTH FROM o.order_datetime) IN (9, 10, 11) THEN '4. Осень'
    END AS season,
    c.name AS category,
    SUM(oi.quantity) AS total_cups_sold
FROM order_item oi
JOIN orders o ON oi.order_id = o.order_id
JOIN drink d ON oi.drink_id = d.drink_id
JOIN category c ON d.category_id = c.category_id
WHERE c.category_id IN (1, 4)
GROUP BY season, c.name
ORDER BY season, total_cups_sold DESC;

-- Летом больше выручка и средний чек
SELECT 
    CASE 
        WHEN EXTRACT(MONTH FROM order_datetime) IN (12, 1, 2) THEN '1. Зима'
        WHEN EXTRACT(MONTH FROM order_datetime) IN (3, 4, 5) THEN '2. Весна'
        WHEN EXTRACT(MONTH FROM order_datetime) IN (6, 7, 8) THEN '3. Лето'
        WHEN EXTRACT(MONTH FROM order_datetime) IN (9, 10, 11) THEN '4. Осень'
    END AS season,
    COUNT(order_id) AS count_orders,
    SUM(total_amount) AS total_revenue,
    ROUND(AVG(total_amount), 2) AS avg_check
FROM orders
GROUP BY season
ORDER BY season;

-- Утром кофе, вечером десерты
SELECT 
    CASE 
        WHEN EXTRACT(HOUR FROM o.order_datetime) < 12 THEN '1. Утро (до 12)'
        WHEN EXTRACT(HOUR FROM o.order_datetime) BETWEEN 12 AND 18 THEN '2. День (12-18)'
        ELSE '3. Вечер (после 18)'
    END AS time_of_day,
    c.name AS category,
    SUM(oi.quantity) AS drinks_sold
FROM order_item oi
JOIN orders o ON oi.order_id = o.order_id
JOIN drink d ON oi.drink_id = d.drink_id
JOIN category c ON d.category_id = c.category_id
GROUP BY time_of_day, c.name
ORDER BY time_of_day, drinks_sold DESC;

SELECT *
FROM category;

SELECT *
FROM client;

SELECT *
FROM orders;

SELECT *
FROM drink;

SELECT *
FROM employee;

SELECT *
FROM order_item;

SELECT *
FROM shift;