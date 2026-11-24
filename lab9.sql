-- ============================================================
-- Laboratory Work 9: Stored Procedures and User-Defined Functions
    --Aidana Kaibulla
-- Complete SQL Solution for PostgreSQL (DataGrip)
-- ============================================================

SELECT
    (SELECT COUNT(*) FROM stations) AS stations,
    (SELECT COUNT(*) FROM bikes)    AS bikes,
    (SELECT COUNT(*) FROM members)  AS members,
    (SELECT COUNT(*) FROM rentals)  AS rentals;


-- ============================================================
-- PART 2: Your First Function
-- ============================================================

-- Exercise 2.1: A function over one row
CREATE OR REPLACE FUNCTION rental_days(p_rental_id INT)
RETURNS INT AS $$
DECLARE
    v_days INT;
BEGIN
    SELECT end_date - start_date
    INTO v_days
    FROM rentals
    WHERE rental_id = p_rental_id;

    RETURN v_days;
END;
$$ LANGUAGE plpgsql;

-- Тестовые вызовы 2.1:
SELECT rental_days(2);
SELECT rental_days(11);
SELECT rental_days(19);
SELECT rental_days(999);


-- Exercise 2.2: A function over many rows
CREATE OR REPLACE FUNCTION member_rental_count(p_member_id INT)
RETURNS INT AS $$
DECLARE
    v_cnt INT;
BEGIN
    SELECT COUNT(*)
    INTO v_cnt
    FROM rentals
    WHERE member_id = p_member_id;

    RETURN v_cnt;
END;
$$ LANGUAGE plpgsql;

-- Тестовые вызовы 2.2:
SELECT member_rental_count(1);
SELECT member_rental_count(5);
SELECT member_rental_count(6);
SELECT member_rental_count(99);


-- Exercise 2.3: Returning text
CREATE OR REPLACE FUNCTION station_city(p_station_id INT)
RETURNS VARCHAR AS $$
DECLARE
    v_city VARCHAR;
BEGIN
    SELECT city
    INTO v_city
    FROM stations
    WHERE station_id = p_station_id;

    RETURN v_city;
END;
$$ LANGUAGE plpgsql;

-- Тестовые вызовы 2.3:
SELECT station_city(30);
SELECT station_city(77);


-- Exercise 2.4: Using a function inside a query
SELECT
    rental_id,
    member_id,
    rental_days(rental_id) AS duration_days
FROM rentals
WHERE rental_days(rental_id) > 4
ORDER BY duration_days DESC, rental_id ASC;


-- ============================================================
-- PART 3: Parameter Modes
-- ============================================================

-- Exercise 3.1: IN parameters
CREATE OR REPLACE FUNCTION fee_with_discount(p_fee NUMERIC, p_percent NUMERIC)
RETURNS NUMERIC AS $$
BEGIN
    RETURN ROUND(p_fee * (1 - p_percent / 100.0), 2);
END;
$$ LANGUAGE plpgsql;

-- Тестовый вызов 3.1:
SELECT fee_with_discount(74.00, 15);


-- Exercise 3.2: OUT parameters
CREATE OR REPLACE FUNCTION member_stats(
    p_member_id INT,
    OUT rental_cnt INT,
    OUT total_fee NUMERIC,
    OUT last_start DATE
)
AS $$
BEGIN
    SELECT
        COUNT(*),
        COALESCE(SUM(fee), 0),
        MAX(start_date)
    INTO
        rental_cnt,
        total_fee,
        last_start
    FROM rentals
    WHERE member_id = p_member_id;
END;
$$ LANGUAGE plpgsql;

-- Тестовые вызовы 3.2:
SELECT member_stats(3);
SELECT * FROM member_stats(3);
SELECT * FROM member_stats(6);


-- Exercise 3.3: INOUT parameters
CREATE OR REPLACE FUNCTION apply_late_fee(INOUT p_fee NUMERIC)
AS $$
BEGIN
    p_fee := COALESCE(p_fee, 0) + 5.00;
END;
$$ LANGUAGE plpgsql;

-- Тестовый вызов 3.3 (для аренды 1 fee = 13.50):
SELECT apply_late_fee((SELECT fee FROM rentals WHERE rental_id = 1));


-- Exercise 3.4: VARIADIC parameters
CREATE OR REPLACE FUNCTION fee_summary(
    VARIADIC p_fees NUMERIC[],
    OUT total NUMERIC,
    OUT average NUMERIC,
    OUT largest NUMERIC
)
AS $$
BEGIN
    SELECT
        SUM(p_fees[i]),
        ROUND(AVG(p_fees[i]), 2),
        MAX(p_fees[i])
    INTO
        total,
        average,
        largest
    FROM generate_subscripts(p_fees, 1) AS g(i);
END;
$$ LANGUAGE plpgsql;

-- Тестовый вызов 3.4:
SELECT * FROM fee_summary(13.50, 35.00, 18.50, 31.50);


-- ============================================================
-- PART 4: Default Values and Function Overloading
-- ============================================================

-- Exercise 4.1: A function with one parameter
CREATE OR REPLACE FUNCTION total_fees(p_member_id INT)
RETURNS NUMERIC AS $$
DECLARE
    v_total NUMERIC;
BEGIN
    SELECT COALESCE(SUM(fee), 0)
    INTO v_total
    FROM rentals
    WHERE member_id = p_member_id;

    RETURN v_total;
END;
$$ LANGUAGE plpgsql;

-- Тестовые вызовы 4.1:
SELECT total_fees(1);
SELECT total_fees(6);


-- Exercise 4.2: Overloading the name
CREATE OR REPLACE FUNCTION total_fees(p_member_id INT, p_from_date DATE)
RETURNS NUMERIC AS $$
DECLARE
    v_total NUMERIC;
BEGIN
    SELECT COALESCE(SUM(fee), 0)
    INTO v_total
    FROM rentals
    WHERE member_id = p_member_id
      AND start_date >= p_from_date;

    RETURN v_total;
END;
$$ LANGUAGE plpgsql;

-- Тестовые вызовы 4.2:
SELECT total_fees(1, DATE '2024-01-01');
SELECT total_fees(1, DATE '2025-01-01');

-- Просмотр перегруженных версий через pg_proc (аналог \df total_fees в DataGrip):
SELECT
    p.proname AS func_name,
    pg_get_function_identity_arguments(p.oid) AS args,
    pg_get_function_result(p.oid) AS return_type
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname = 'total_fees'
  AND n.nspname = 'public';


-- Exercise 4.3: Giving a parameter a default value
CREATE OR REPLACE FUNCTION total_fees(
    p_member_id INT,
    p_from_date DATE DEFAULT DATE '2025-01-01'
)
RETURNS NUMERIC AS $$
DECLARE
    v_total NUMERIC;
BEGIN
    SELECT COALESCE(SUM(fee), 0)
    INTO v_total
    FROM rentals
    WHERE member_id = p_member_id
      AND start_date >= p_from_date;

    RETURN v_total;
END;
$$ LANGUAGE plpgsql;

-- Вызов, приводящий к ошибке неоднозначности:
-- SELECT total_fees(1);


-- Exercise 4.4: Resolving the ambiguity
DROP FUNCTION total_fees(INTEGER);

-- Теперь вызов работает однозначно:
SELECT total_fees(1);


-- Exercise 4.5: Overloading on type, not just on count
CREATE OR REPLACE FUNCTION total_fees(p_member_name VARCHAR)
RETURNS NUMERIC AS $$
DECLARE
    v_total NUMERIC;
BEGIN
    SELECT COALESCE(SUM(r.fee), 0)
    INTO v_total
    FROM rentals r
    JOIN members m ON m.member_id = r.member_id
    WHERE m.full_name = p_member_name;

    RETURN v_total;
END;
$$ LANGUAGE plpgsql;

-- Тестовые вызовы 4.5:
SELECT total_fees('Aisha Nurlanova');
SELECT total_fees(1);


-- ============================================================
-- PART 5: Functions That Return a Table
-- ============================================================

-- Exercise 5.1: Search by pattern
CREATE OR REPLACE FUNCTION find_bikes(p_pattern VARCHAR)
RETURNS TABLE (
    found_id INT,
    found_model VARCHAR,
    found_rate NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        b.bike_id,
        b.model,
        b.daily_rate
    FROM bikes b
    WHERE b.model ILIKE p_pattern
    ORDER BY b.bike_id;
END;
$$ LANGUAGE plpgsql;

-- Тестовые вызовы 5.1:
SELECT * FROM find_bikes('%road%');
SELECT * FROM find_bikes('%Mini');
SELECT find_bikes('%road%');


-- Exercise 5.2: A table from a join
CREATE OR REPLACE FUNCTION member_history(p_member_id INT)
RETURNS TABLE (
    rental_id INT,
    bike_model VARCHAR,
    station_name VARCHAR,
    duration_days INT,
    fee NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        r.rental_id,
        b.model,
        s.station_name,
        (r.end_date - r.start_date)::INT,
        r.fee
    FROM rentals r
    JOIN bikes b ON b.bike_id = r.bike_id
    LEFT JOIN stations s ON s.station_id = b.station_id
    WHERE r.member_id = p_member_id
    ORDER BY r.start_date;
END;
$$ LANGUAGE plpgsql;

-- Тестовый вызов 5.2:
SELECT * FROM member_history(3);


-- Exercise 5.3: When the column names collide
-- Проблемный вариант (создаётся без ошибки, но падает при вызове):
CREATE OR REPLACE FUNCTION bike_list(p_station_id INT)
RETURNS TABLE (bike_id INT, model VARCHAR) AS $$
BEGIN
    RETURN QUERY SELECT bike_id, model FROM bikes WHERE station_id = p_station_id;
END;
$$ LANGUAGE plpgsql;

-- Вызов проблемного варианта:
-- SELECT * FROM bike_list(10);

-- Исправление 1: переименование выходных колонок
CREATE OR REPLACE FUNCTION bike_list_renamed(p_station_id INT)
RETURNS TABLE (out_bike_id INT, out_model VARCHAR) AS $$
BEGIN
    RETURN QUERY
    SELECT bike_id, model
    FROM bikes
    WHERE station_id = p_station_id
    ORDER BY bike_id;
END;
$$ LANGUAGE plpgsql;

SELECT * FROM bike_list_renamed(10);

-- Исправление 2: сохранение имён выходных колонок и квалификация через алиас таблицы
CREATE OR REPLACE FUNCTION bike_list(p_station_id INT)
RETURNS TABLE (bike_id INT, model VARCHAR) AS $$
BEGIN
    RETURN QUERY
    SELECT b.bike_id, b.model
    FROM bikes AS b
    WHERE b.station_id = p_station_id
    ORDER BY b.bike_id;
END;
$$ LANGUAGE plpgsql;

SELECT * FROM bike_list(10);


-- Exercise 5.4: Casting the output
CREATE OR REPLACE FUNCTION station_board(p_city VARCHAR)
RETURNS TABLE (
    s_name VARCHAR,
    s_bikes INT,
    s_free INT
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        s.station_name,
        COUNT(b.bike_id)::INT AS s_bikes,
        (s.capacity - COUNT(b.bike_id))::INT AS s_free
    FROM stations s
    LEFT JOIN bikes b ON b.station_id = s.station_id
    WHERE s.city = p_city
    GROUP BY s.station_id, s.station_name, s.capacity
    ORDER BY s.station_id;
END;
$$ LANGUAGE plpgsql;

-- Тестовый вызов 5.4:
SELECT * FROM station_board('Almaty');


-- ============================================================
-- PART 6: Block Structure, DO Blocks and Subblocks
-- ============================================================

-- Exercise 6.1: An anonymous block
DO $$
<<rental_report>>
DECLARE
    v_total_rentals INTEGER := 0;
BEGIN
    SELECT COUNT(*)
    INTO v_total_rentals
    FROM rentals;

    RAISE NOTICE 'The rentals table holds % rows.', v_total_rentals;
END rental_report $$;


-- Exercise 6.2: A subblock and a hidden variable
DO $$
<<outer_block>>
DECLARE
    fee_total NUMERIC;
BEGIN
    SELECT COALESCE(SUM(fee), 0)
    INTO fee_total
    FROM rentals;

    RAISE NOTICE 'Outer fee_total before subblock: %', fee_total;

    <<inner_block>>
    DECLARE
        fee_total NUMERIC;
    BEGIN
        SELECT COALESCE(SUM(fee), 0)
        INTO fee_total
        FROM rentals
        WHERE start_date >= DATE '2025-01-01';

        RAISE NOTICE 'Inner (subblock) fee_total: %', fee_total;
        RAISE NOTICE 'Outer fee_total accessed via label: %', outer_block.fee_total;
    END inner_block;

    RAISE NOTICE 'Outer fee_total after subblock: %', fee_total;
END outer_block $$;


-- Exercise 6.3: Declarations are local
-- 1) Сначала вариант, где второй subblock пытается обратиться к переменной первого subblock (вызовет ошибку):
/*
DO $$
BEGIN
    DECLARE
        v_sub1_var TEXT := 'Hello from subblock 1';
    BEGIN
        RAISE NOTICE '%', v_sub1_var;
    END;

    DECLARE
    BEGIN
        RAISE NOTICE '%', v_sub1_var;
    END;
END $$;
*/

-- 2) Переносим объявление во внешний блок — теперь оба подблока видят переменную:
DO $$
DECLARE
    v_shared_var TEXT := 'Shared variable from outer block';
BEGIN
    BEGIN
        RAISE NOTICE 'Subblock 1 sees: %', v_shared_var;
    END;

    BEGIN
        RAISE NOTICE 'Subblock 2 sees: %', v_shared_var;
    END;
END $$;


-- Exercise 6.4: From a block to a function
CREATE OR REPLACE FUNCTION fee_split(
    p_from_date DATE,
    OUT before_total NUMERIC,
    OUT after_total NUMERIC
)
AS $$
BEGIN
    SELECT COALESCE(SUM(fee), 0)
    INTO before_total
    FROM rentals
    WHERE start_date < p_from_date;

    SELECT COALESCE(SUM(fee), 0)
    INTO after_total
    FROM rentals
    WHERE start_date >= p_from_date;
END;
$$ LANGUAGE plpgsql;

-- Тестовый вызов и проверка суммы:
SELECT * FROM fee_split(DATE '2025-01-01');

SELECT
    fs.before_total,
    fs.after_total,
    (fs.before_total + fs.after_total) AS split_sum,
    (SELECT SUM(fee) FROM rentals) AS full_table_sum
FROM fee_split(DATE '2025-01-01') AS fs;


-- ============================================================
-- PART 7: Practical Scenarios
-- ============================================================

-- Exercise 7.1: Station occupancy
-- При capacity = 0 возвращаем 0.0 (или NULL, но 0.0 нагляднее для загрузки станции без слотов)
CREATE OR REPLACE FUNCTION station_load(
    p_station_id INT,
    OUT bikes_parked INT,
    OUT capacity_pct NUMERIC
)
AS $$
DECLARE
    v_capacity INT;
BEGIN
    SELECT capacity
    INTO v_capacity
    FROM stations
    WHERE station_id = p_station_id;

    SELECT COUNT(*)::INT
    INTO bikes_parked
    FROM bikes
    WHERE station_id = p_station_id;

    IF v_capacity IS NULL OR v_capacity = 0 THEN
        capacity_pct := 0.0;
    ELSE
        capacity_pct := ROUND((bikes_parked::NUMERIC / v_capacity) * 100, 1);
    END IF;
END;
$$ LANGUAGE plpgsql;

-- Тестовый вызов для всех станций:
SELECT s.station_id, s.station_name, l.*
FROM stations s, LATERAL station_load(s.station_id) l
ORDER BY s.station_id;


-- Exercise 7.2: Top members, with a default
CREATE OR REPLACE FUNCTION top_members(p_limit INT DEFAULT 3)
RETURNS TABLE (
    member_name VARCHAR,
    rental_count BIGINT,
    total_spent NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        m.full_name,
        COUNT(r.rental_id) AS rental_count,
        COALESCE(SUM(r.fee), 0) AS total_spent
    FROM members m
    LEFT JOIN rentals r ON r.member_id = m.member_id
    GROUP BY m.member_id, m.full_name
    ORDER BY total_spent DESC, rental_count DESC, m.member_id ASC
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql;

-- Тестовые вызовы 7.2:
SELECT * FROM top_members();
SELECT * FROM top_members(6);


-- Exercise 7.3: An invoice for an open rental
CREATE OR REPLACE FUNCTION rental_invoice(p_rental_id INT)
RETURNS TABLE (
    member_name VARCHAR,
    bike_model VARCHAR,
    days INT,
    amount_owed NUMERIC,
    status TEXT
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        m.full_name,
        b.model,
        (COALESCE(r.end_date, CURRENT_DATE) - r.start_date)::INT AS days,
        ROUND(((COALESCE(r.end_date, CURRENT_DATE) - r.start_date) * b.daily_rate)::NUMERIC, 2) AS amount_owed,
        CASE
            WHEN r.end_date IS NULL THEN 'OPEN'
            ELSE 'CLOSED'
        END AS status
    FROM rentals r
    JOIN members m ON m.member_id = r.member_id
    JOIN bikes b ON b.bike_id = r.bike_id
    WHERE r.rental_id = p_rental_id;
END;
$$ LANGUAGE plpgsql;

-- Тестовые вызовы 7.3:
SELECT * FROM rental_invoice(11);
SELECT * FROM rental_invoice(19);


-- Exercise 7.4: A report per city
CREATE OR REPLACE FUNCTION city_report(p_city VARCHAR)
RETURNS TABLE (
    member_count BIGINT,
    rental_count BIGINT,
    total_revenue NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        COUNT(DISTINCT m.member_id) AS member_count,
        COUNT(r.rental_id) AS rental_count,
        COALESCE(SUM(r.fee), 0) AS total_revenue
    FROM members m
    LEFT JOIN rentals r ON r.member_id = m.member_id
    WHERE m.city = p_city;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION city_report(p_city VARCHAR, p_from_date DATE)
RETURNS TABLE (
    member_count BIGINT,
    rental_count BIGINT,
    total_revenue NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        COUNT(DISTINCT m.member_id) AS member_count,
        COUNT(r.rental_id) AS rental_count,
        COALESCE(SUM(r.fee), 0) AS total_revenue
    FROM members m
    LEFT JOIN rentals r
           ON r.member_id = m.member_id
          AND r.start_date >= p_from_date
    WHERE m.city = p_city;
END;
$$ LANGUAGE plpgsql;

-- Тестовые вызовы 7.4:
SELECT * FROM city_report('Almaty');
SELECT * FROM city_report('Almaty', DATE '2025-01-01');