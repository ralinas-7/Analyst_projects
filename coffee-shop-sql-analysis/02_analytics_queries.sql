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
-- Обогащение данных: Квартильный анализ клиентов (NTILE)
SELECT 
    quartile AS "Группа (A-D)",
    COUNT(*) AS "Кол-во клиентов",
    SUM(total_spent)::numeric AS "Общая выручка",
    ROUND(SUM(total_spent) * 100.0 / SUM(SUM(total_spent)) OVER (), 2) AS "Доля в выручке (%)"
FROM (
    SELECT 
        client_id, 
        SUM(total_amount) AS total_spent,
        NTILE(4) OVER (ORDER BY SUM(total_amount) DESC) AS quartile
    FROM orders
    GROUP BY client_id
) AS client_stats
GROUP BY quartile
ORDER BY quartile;