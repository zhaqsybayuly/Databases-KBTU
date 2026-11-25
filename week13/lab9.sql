-- Lab Work 9: Stored Procedures (User-Defined Functions)
-- Student: Kamal Zhanserik
-- Student ID: 25B031305
-- PostgreSQL 17, DataGrip
--
-- The output of every test call is pasted below it as a comment.
-- Calls that are supposed to fail are commented out, with the exact error under them.

-- separate schema so the script always starts clean and does not touch older labs
DROP SCHEMA IF EXISTS lab9 CASCADE;
CREATE SCHEMA lab9;
SET search_path TO lab9;


-- ==================== PART 1: SETUP ====================

CREATE TABLE stations (
    station_id   INT PRIMARY KEY,
    station_name VARCHAR(50) NOT NULL,
    city         VARCHAR(40) NOT NULL,
    capacity     INT NOT NULL
);

CREATE TABLE bikes (
    bike_id    INT PRIMARY KEY,
    model      VARCHAR(50) NOT NULL,
    station_id INT REFERENCES stations(station_id),
    daily_rate NUMERIC(8,2) NOT NULL
);

CREATE TABLE members (
    member_id INT PRIMARY KEY,
    full_name VARCHAR(60) NOT NULL,
    city      VARCHAR(40) NOT NULL,
    joined_on DATE NOT NULL
);

CREATE TABLE rentals (
    rental_id  INT PRIMARY KEY,
    member_id  INT REFERENCES members(member_id),
    bike_id    INT REFERENCES bikes(bike_id),
    start_date DATE NOT NULL,
    end_date   DATE,
    fee        NUMERIC(8,2)
);

INSERT INTO stations VALUES
 (10, 'Central Park', 'Almaty',   4),
 (20, 'Riverside',    'Almaty',   3),
 (30, 'Expo Gate',    'Astana',   5),
 (40, 'Old Town',     'Shymkent', 2),
 (50, 'Depot',        'Astana',   0);

INSERT INTO bikes VALUES
 (101, 'City Cruiser', 10, 4.50),
 (102, 'City Cruiser', 10, 4.50),
 (103, 'Mountain X',   20, 7.00),
 (104, 'Mountain X',   30, 7.00),
 (105, 'Road Sprint',  30, 9.25),
 (106, 'Folding Mini', 40, 3.75),
 (107, 'Cargo Hauler', 20, 12.00),
 (108, 'Road Sprint',  10, 9.25);

INSERT INTO members VALUES
 (1, 'Aisha Nurlanova', 'Almaty',   DATE '2023-03-14'),
 (2, 'Daniyar Serik',   'Almaty',   DATE '2023-07-02'),
 (3, 'Marta Kowalski',  'Astana',   DATE '2024-01-20'),
 (4, 'Chen Wei',        'Astana',   DATE '2024-05-11'),
 (5, 'Omar Haddad',     'Shymkent', DATE '2024-09-30'),
 (6, 'Elena Petrova',   'Almaty',   DATE '2025-02-05');

INSERT INTO rentals VALUES
 ( 1, 1, 101, DATE '2024-04-05', DATE '2024-04-08', 13.50),
 ( 2, 1, 103, DATE '2024-06-11', DATE '2024-06-16', 35.00),
 ( 3, 1, 108, DATE '2025-02-02', DATE '2025-02-04', 18.50),
 ( 4, 1, 102, DATE '2025-05-20', DATE '2025-05-27', 31.50),
 ( 5, 2, 101, DATE '2024-05-01', DATE '2024-05-02', 4.50),
 ( 6, 2, 107, DATE '2024-11-15', DATE '2024-11-19', 48.00),
 ( 7, 2, 107, DATE '2025-03-08', DATE '2025-03-14', 72.00),
 ( 8, 3, 104, DATE '2024-02-14', DATE '2024-02-18', 28.00),
 ( 9, 3, 105, DATE '2024-08-03', DATE '2024-08-06', 27.75),
 (10, 3, 104, DATE '2025-01-09', DATE '2025-01-10', 7.00),
 (11, 3, 105, DATE '2025-06-01', DATE '2025-06-09', 74.00),
 (12, 4, 104, DATE '2024-07-19', DATE '2024-07-21', 14.00),
 (13, 4, 105, DATE '2025-04-12', DATE '2025-04-15', 27.75),
 (14, 4, 103, DATE '2025-07-23', DATE '2025-07-29', 42.00),
 (15, 5, 106, DATE '2024-10-05', DATE '2024-10-12', 26.25),
 (16, 5, 106, DATE '2025-01-18', DATE '2025-01-20', 7.50),
 (17, 5, 106, DATE '2025-08-14', DATE '2025-08-21', 26.25),
 (18, 2, 102, DATE '2025-09-02', DATE '2025-09-05', 13.50),
 (19, 1, 101, DATE '2025-10-10', NULL,              NULL),
 (20, 4, 108, DATE '2024-12-28', DATE '2025-01-03', 55.50),
 (21, 3, 103, DATE '2025-02-26', DATE '2025-03-02', 28.00),
 (22, 5, 104, DATE '2025-05-05', DATE '2025-05-08', 21.00);

-- verify setup
SELECT (SELECT COUNT(*) FROM stations) AS stations,
       (SELECT COUNT(*) FROM bikes)    AS bikes,
       (SELECT COUNT(*) FROM members)  AS members,
       (SELECT COUNT(*) FROM rentals)  AS rentals;
-- stations | bikes | members | rentals
--        5 |     8 |       6 |      22


-- ==================== PART 2: FIRST FUNCTIONS ====================

-- Exercise 2.1
CREATE OR REPLACE FUNCTION rental_days(p_rental_id INT) RETURNS INT AS $$
DECLARE
    v_days INT;
BEGIN
    SELECT end_date - start_date INTO v_days
    FROM rentals
    WHERE rental_id = p_rental_id;
    RETURN v_days;
END; $$ LANGUAGE plpgsql;

SELECT rental_days(2);    -- 5
SELECT rental_days(11);   -- 8
SELECT rental_days(19);   -- NULL
SELECT rental_days(999);  -- NULL
/*
Q: rental 19 and rental 999 both give NULL, but not for the same reason.
   Rental 19 exists, but its end_date is NULL (still open), and NULL - date = NULL.
   Rental 999 does not exist at all: SELECT ... INTO finds no row, so v_days just
   stays NULL (the initial value of every variable).
*/

-- Exercise 2.2
CREATE OR REPLACE FUNCTION member_rental_count(p_member_id INT) RETURNS INT AS $$
DECLARE
    v_cnt INT;
BEGIN
    SELECT COUNT(*) INTO v_cnt
    FROM rentals
    WHERE member_id = p_member_id;
    RETURN v_cnt;
END; $$ LANGUAGE plpgsql;

SELECT member_rental_count(1);   -- 5
SELECT member_rental_count(5);   -- 4
SELECT member_rental_count(6);   -- 0
SELECT member_rental_count(99);  -- 0
/*
Q: COUNT(*) is an aggregate without GROUP BY, so it always returns exactly one row,
   even if no rows matched. The count of zero rows is 0, not NULL. That's why member 6
   (exists, no rentals) and member 99 (doesn't exist) look the same.
*/

-- Exercise 2.3
CREATE OR REPLACE FUNCTION station_city(p_station_id INT) RETURNS VARCHAR AS $$
DECLARE
    v_city VARCHAR;
BEGIN
    SELECT city INTO v_city
    FROM stations
    WHERE station_id = p_station_id;
    RETURN v_city;
END; $$ LANGUAGE plpgsql;

SELECT station_city(30);  -- Astana
SELECT station_city(77);  -- NULL (no such station)

-- Exercise 2.4
SELECT rental_id, member_id, rental_days(rental_id) AS days
FROM rentals
WHERE rental_days(rental_id) > 4
ORDER BY days DESC, rental_id;
-- rental_id | member_id | days
--        11 |         3 |    8
--         4 |         1 |    7
--        15 |         5 |    7
--        17 |         5 |    7
--         7 |         2 |    6
--        14 |         4 |    6
--        20 |         4 |    6
--         2 |         1 |    5
-- (rental 19 is not here because NULL > 4 is not true)


-- ==================== PART 3: PARAMETER MODES ====================

-- Exercise 3.1 (IN)
CREATE OR REPLACE FUNCTION fee_with_discount(p_fee NUMERIC, p_percent NUMERIC) RETURNS NUMERIC AS $$
BEGIN
    RETURN ROUND(p_fee * (100 - p_percent) / 100, 2);
END; $$ LANGUAGE plpgsql;

SELECT fee_with_discount(74.00, 15);  -- 62.90

-- Exercise 3.2 (OUT)
CREATE OR REPLACE FUNCTION member_stats(
    p_member_id    INT,
    OUT rental_cnt INT,
    OUT total_fee  NUMERIC,
    OUT last_start DATE)
AS $$
BEGIN
    SELECT COUNT(*), COALESCE(SUM(fee), 0), MAX(start_date)
    INTO rental_cnt, total_fee, last_start
    FROM rentals
    WHERE member_id = p_member_id;
END; $$ LANGUAGE plpgsql;

SELECT member_stats(3);
-- member_stats
-- (5,164.75,2025-06-01)

SELECT * FROM member_stats(3);
-- rental_cnt | total_fee | last_start
--          5 |    164.75 | 2025-06-01

SELECT * FROM member_stats(6);
-- rental_cnt | total_fee | last_start
--          0 |         0 | NULL
/*
Q: SELECT member_stats(3) gives ONE column with a composite value (a record in brackets).
   SELECT * FROM member_stats(3) expands it into three normal columns.
   Inside a bigger query I would use the FROM form (or (member_stats(3)).total_fee),
   because then I can use the columns separately, filter, join and so on.
   Member 6: 0 rentals, total 0 (because of COALESCE), last_start NULL (MAX of nothing).
*/

-- Exercise 3.3 (INOUT)
CREATE OR REPLACE FUNCTION apply_late_fee(INOUT p_fee NUMERIC) AS $$
BEGIN
    p_fee := p_fee + 5.00;
END; $$ LANGUAGE plpgsql;

SELECT apply_late_fee(fee) FROM rentals WHERE rental_id = 1;  -- 13.50 + 5 = 18.50
/*
Q: An INOUT parameter is also an output parameter. The function returns the value
   of its output parameters automatically when it ends, so no RETURNS and no RETURN
   are needed - the return type is taken from the INOUT parameter.
*/

-- Exercise 3.4 (VARIADIC)
CREATE OR REPLACE FUNCTION fee_summary(
    VARIADIC p_fees NUMERIC[],
    OUT total   NUMERIC,
    OUT average NUMERIC,
    OUT largest NUMERIC)
AS $$
BEGIN
    SELECT SUM(p_fees[i]), ROUND(AVG(p_fees[i]), 2), MAX(p_fees[i])
    INTO total, average, largest
    FROM generate_subscripts(p_fees, 1) g(i);
END; $$ LANGUAGE plpgsql;

SELECT * FROM fee_summary(13.50, 35.00, 18.50, 31.50);
-- total | average | largest
-- 98.50 |   24.63 |   35.00

-- SELECT * FROM fee_summary();
-- ERROR:  function fee_summary() does not exist
-- LINE 1: SELECT * FROM fee_summary();
--                       ^
-- HINT:  No function matches the given name and argument types. You might need to add explicit type casts.
/*
Q: With no arguments it fails - a VARIADIC parameter needs at least one value,
   PostgreSQL does not pass an empty array by itself.
   VARIADIC must be last because it "eats" all remaining arguments. If there was a
   parameter after it, PostgreSQL could not know where the list ends
   (for f(VARIADIC a NUMERIC[], b NUMERIC) and f(1,2,3) - is b = 3 or part of the list?).
*/

-- Exercise 3.5
/*
(a) id of the row to look up -> IN: the function only reads it, nothing goes back.
(b) running balance passed in and returned updated -> INOUT: same value goes in and comes back changed.
(c) list of station ids of unknown length -> VARIADIC: caller can pass any number of ids.
(d) two statistics from one pass over a table -> OUT (two OUT parameters): one function call
    returns both values as columns.
*/


-- ==================== PART 4: DEFAULTS AND OVERLOADING ====================

-- Exercise 4.1
CREATE OR REPLACE FUNCTION total_fees(p_member_id INT) RETURNS NUMERIC AS $$
DECLARE
    v_total NUMERIC;
BEGIN
    SELECT COALESCE(SUM(fee), 0) INTO v_total
    FROM rentals
    WHERE member_id = p_member_id;
    RETURN v_total;
END; $$ LANGUAGE plpgsql;

SELECT total_fees(1);  -- 98.50
SELECT total_fees(6);  -- 0

-- Exercise 4.2
CREATE OR REPLACE FUNCTION total_fees(p_member_id INT, p_from_date DATE) RETURNS NUMERIC AS $$
DECLARE
    v_total NUMERIC;
BEGIN
    SELECT COALESCE(SUM(fee), 0) INTO v_total
    FROM rentals
    WHERE member_id = p_member_id
      AND start_date >= p_from_date;
    RETURN v_total;
END; $$ LANGUAGE plpgsql;

SELECT total_fees(1, DATE '2024-01-01');  -- 98.50
SELECT total_fees(1, DATE '2025-01-01');  -- 50.00 (18.50 + 31.50, rental 19 has NULL fee)

-- \df does not work in DataGrip (psql only), so pg_proc:
SELECT proname, pg_get_function_arguments(oid) AS arguments, pg_get_function_result(oid) AS returns
FROM pg_proc
WHERE proname = 'total_fees'
ORDER BY pronargs;
-- proname    | arguments                             | returns
-- total_fees | p_member_id integer                   | numeric
-- total_fees | p_member_id integer, p_from_date date | numeric

-- Exercise 4.3
CREATE OR REPLACE FUNCTION total_fees(p_member_id INT,
                                      p_from_date DATE DEFAULT DATE '2025-01-01')
RETURNS NUMERIC AS $$
DECLARE
    v_total NUMERIC;
BEGIN
    SELECT COALESCE(SUM(fee), 0) INTO v_total
    FROM rentals
    WHERE member_id = p_member_id
      AND start_date >= p_from_date;
    RETURN v_total;
END; $$ LANGUAGE plpgsql;

-- SELECT total_fees(1);
-- ERROR:  function total_fees(integer) is not unique
-- LINE 1: SELECT total_fees(1);
--                ^
-- HINT:  Could not choose a best candidate function. You might need to add explicit type casts.
/*
Q: Now there are two functions that can take total_fees(1):
   total_fees(INT) exactly, and total_fees(INT, DATE) with the date filled from the default.
   Both match one integer equally well, so PostgreSQL has no rule to prefer one and stops.
*/

-- Exercise 4.4
DROP FUNCTION total_fees(INTEGER);

SELECT total_fees(1);  -- 50.00
/*
Q: Now only total_fees(INT, DATE DEFAULT '2025-01-01') is left, so it answers,
   and it sums only rentals from 2025-01-01: 50.00.
   If I dropped the other one (INT, DATE) instead, total_fees(INT) would answer and
   return 98.50 (all rentals). So the answer depends on which version is left.
*/

-- Exercise 4.5
CREATE OR REPLACE FUNCTION total_fees(p_full_name VARCHAR) RETURNS NUMERIC AS $$
DECLARE
    v_total NUMERIC;
BEGIN
    SELECT COALESCE(SUM(r.fee), 0) INTO v_total
    FROM members m
    JOIN rentals r ON r.member_id = m.member_id
    WHERE m.full_name = p_full_name;
    RETURN v_total;
END; $$ LANGUAGE plpgsql;

SELECT total_fees('Aisha Nurlanova');  -- 98.50
SELECT total_fees(1);                  -- 50.00
/*
Q: No error, because the new version has a different argument TYPE (VARCHAR).
   A text literal goes to the VARCHAR version, an integer goes to the (INT, DATE) version.
   There is never a case where both fit equally, so nothing is ambiguous.
   'Aisha Nurlanova' -> total_fees(VARCHAR) -> all her rentals = 98.50
   1 -> total_fees(INT, DATE DEFAULT 2025-01-01) -> only 2025 rentals = 50.00
   Same member, different numbers because the second one uses the date filter from the default.
*/


-- ==================== PART 5: FUNCTIONS THAT RETURN A TABLE ====================

-- Exercise 5.1
CREATE OR REPLACE FUNCTION find_bikes(p_pattern VARCHAR)
RETURNS TABLE (found_id INT, found_model VARCHAR, found_rate NUMERIC) AS $$
BEGIN
    RETURN QUERY
    SELECT b.bike_id, b.model, b.daily_rate
    FROM bikes b
    WHERE b.model ILIKE p_pattern
    ORDER BY b.bike_id;
END; $$ LANGUAGE plpgsql;

SELECT * FROM find_bikes('%road%');
-- found_id | found_model | found_rate
--      105 | Road Sprint |       9.25
--      108 | Road Sprint |       9.25

SELECT * FROM find_bikes('%Mini');
-- found_id | found_model  | found_rate
--      106 | Folding Mini |       3.75

SELECT find_bikes('%road%');
-- find_bikes
-- (105,"Road Sprint",9.25)
-- (108,"Road Sprint",9.25)
/*
Q: Without FROM, every row comes as one column with a composite value (record),
   not three separate columns. With FROM the function is used as a table and its
   output columns are expanded.
*/

-- Exercise 5.2
CREATE OR REPLACE FUNCTION member_history(p_member_id INT)
RETURNS TABLE (h_rental_id INT, h_model VARCHAR, h_station VARCHAR, h_days INT, h_fee NUMERIC) AS $$
BEGIN
    RETURN QUERY
    SELECT r.rental_id, b.model, s.station_name, r.end_date - r.start_date, r.fee
    FROM rentals r
    JOIN bikes b    ON b.bike_id = r.bike_id
    JOIN stations s ON s.station_id = b.station_id
    WHERE r.member_id = p_member_id
    ORDER BY r.start_date;
END; $$ LANGUAGE plpgsql;

SELECT * FROM member_history(3);
-- h_rental_id | h_model     | h_station | h_days | h_fee
--           8 | Mountain X  | Expo Gate |      4 | 28.00
--           9 | Road Sprint | Expo Gate |      3 | 27.75
--          10 | Mountain X  | Expo Gate |      1 |  7.00
--          21 | Mountain X  | Riverside |      4 | 28.00
--          11 | Road Sprint | Expo Gate |      8 | 74.00

-- Exercise 5.3
CREATE OR REPLACE FUNCTION bike_list(p_station_id INT)
RETURNS TABLE (bike_id INT, model VARCHAR) AS $$
BEGIN
    RETURN QUERY SELECT bike_id, model FROM bikes WHERE station_id = p_station_id;
END; $$ LANGUAGE plpgsql;

-- SELECT * FROM bike_list(10);
-- ERROR:  column reference "bike_id" is ambiguous
-- LINE 1: SELECT bike_id, model FROM bikes WHERE station_id = p_statio...
--                ^
-- DETAIL:  It could refer to either a PL/pgSQL variable or a table column.
-- QUERY:  SELECT bike_id, model FROM bikes WHERE station_id = p_station_id
-- CONTEXT:  PL/pgSQL function bike_list(integer) line 3 at RETURN QUERY
/*
Q: CREATE only checks the syntax of the body, the SQL inside is not analysed yet.
   It is planned when the function runs for the first time, and only then PostgreSQL
   sees that bike_id is both an output column (a variable) and a column of bikes.
*/

-- fix 1: rename output columns (return type changes, so DROP first)
DROP FUNCTION bike_list(INT);
CREATE FUNCTION bike_list(p_station_id INT)
RETURNS TABLE (out_bike_id INT, out_model VARCHAR) AS $$
BEGIN
    RETURN QUERY SELECT bike_id, model FROM bikes WHERE station_id = p_station_id;
END; $$ LANGUAGE plpgsql;

SELECT * FROM bike_list(10);
-- out_bike_id | out_model
--         101 | City Cruiser
--         102 | City Cruiser
--         108 | Road Sprint

-- fix 2: keep the names, qualify table columns with an alias
DROP FUNCTION bike_list(INT);
CREATE FUNCTION bike_list(p_station_id INT)
RETURNS TABLE (bike_id INT, model VARCHAR) AS $$
BEGIN
    RETURN QUERY SELECT b.bike_id, b.model FROM bikes b WHERE b.station_id = p_station_id;
END; $$ LANGUAGE plpgsql;

SELECT * FROM bike_list(10);
-- bike_id | model
--     101 | City Cruiser
--     102 | City Cruiser
--     108 | Road Sprint

-- Exercise 5.4
-- first version without cast
CREATE OR REPLACE FUNCTION station_board(p_city VARCHAR)
RETURNS TABLE (s_name VARCHAR, s_bikes INT, s_free INT) AS $$
BEGIN
    RETURN QUERY
    SELECT s.station_name, COUNT(b.bike_id), s.capacity - COUNT(b.bike_id)
    FROM stations s
    LEFT JOIN bikes b ON b.station_id = s.station_id
    WHERE s.city = p_city
    GROUP BY s.station_id, s.station_name, s.capacity
    ORDER BY s.station_id;
END; $$ LANGUAGE plpgsql;

-- SELECT * FROM station_board('Almaty');
-- ERROR:  structure of query does not match function result type
-- DETAIL:  Returned type bigint does not match expected type integer in column 2.
-- CONTEXT:  SQL statement "SELECT s.station_name, COUNT(b.bike_id), s.capacity - COUNT(b.bike_id) ..."
-- PL/pgSQL function station_board(character varying) line 3 at RETURN QUERY
/*
Q: COUNT returns BIGINT, but the column is declared INT. RETURN QUERY does not
   convert types automatically, the types must match exactly, so it fails at call time.
   capacity - COUNT(...) is also BIGINT. Fix: cast both with ::INT.
*/

-- fixed version
CREATE OR REPLACE FUNCTION station_board(p_city VARCHAR)
RETURNS TABLE (s_name VARCHAR, s_bikes INT, s_free INT) AS $$
BEGIN
    RETURN QUERY
    SELECT s.station_name, COUNT(b.bike_id)::INT, (s.capacity - COUNT(b.bike_id))::INT
    FROM stations s
    LEFT JOIN bikes b ON b.station_id = s.station_id
    WHERE s.city = p_city
    GROUP BY s.station_id, s.station_name, s.capacity
    ORDER BY s.station_id;
END; $$ LANGUAGE plpgsql;

SELECT * FROM station_board('Almaty');
-- s_name       | s_bikes | s_free
-- Central Park |       3 |      1
-- Riverside    |       2 |      1

SELECT * FROM station_board('Astana');
-- s_name    | s_bikes | s_free
-- Expo Gate |       2 |      3
-- Depot     |       0 |      0


-- ==================== PART 6: BLOCKS ====================

-- Exercise 6.1
DO $$
<<rental_report>>
DECLARE
    total_rentals INTEGER := 0;
BEGIN
    SELECT COUNT(*) INTO total_rentals FROM rentals;
    RAISE NOTICE 'The rentals table holds % rows.', total_rentals;
END rental_report $$;
-- NOTICE:  The rentals table holds 22 rows.

/* label after END does not match:
DO $$
<<rental_report>>
DECLARE
    total_rentals INTEGER := 0;
BEGIN
    SELECT COUNT(*) INTO total_rentals FROM rentals;
    RAISE NOTICE 'The rentals table holds % rows.', total_rentals;
END report $$;

ERROR:  end label "report" differs from block's label "rental_report"
LINE 8: END report $$;
            ^
Q: the block is not executed at all, it's a compile error.
*/

-- Exercise 6.2
DO $$
<<rental_report>>
DECLARE
    total_rentals INTEGER := 0;
    fee_total     NUMERIC;
BEGIN
    SELECT COUNT(*) INTO total_rentals FROM rentals;
    RAISE NOTICE 'The rentals table holds % rows.', total_rentals;

    SELECT SUM(fee) INTO fee_total FROM rentals;
    RAISE NOTICE '1) outer, before subblock: %', fee_total;

    DECLARE
        fee_total NUMERIC;   -- hides the outer fee_total
    BEGIN
        SELECT SUM(fee) INTO fee_total FROM rentals WHERE start_date >= DATE '2025-01-01';
        RAISE NOTICE '2) subblock own value: %', fee_total;
        RAISE NOTICE '3) outer value from subblock: %', rental_report.fee_total;
    END;

    RAISE NOTICE '4) outer, after subblock: %', fee_total;
END rental_report $$;
-- NOTICE:  The rentals table holds 22 rows.
-- NOTICE:  1) outer, before subblock: 621.50
-- NOTICE:  2) subblock own value: 369.00
-- NOTICE:  3) outer value from subblock: 621.50
-- NOTICE:  4) outer, after subblock: 621.50
/*
Q: printed 621.50, 369.00, 621.50, 621.50.
   The assignment inside the subblock did not change the outer variable, it changed
   the subblock's own variable with the same name. A declaration is visible only
   inside its own block, and an inner one hides the outer one (outer is still
   reachable with the label: rental_report.fee_total).
*/

-- Exercise 6.3
/* variable from the first subblock used in the second subblock:
DO $$
<<rental_report>>
DECLARE
    fee_total NUMERIC;
BEGIN
    SELECT SUM(fee) INTO fee_total FROM rentals;
    DECLARE
        fee_2025 NUMERIC;
    BEGIN
        SELECT SUM(fee) INTO fee_2025 FROM rentals WHERE start_date >= DATE '2025-01-01';
        RAISE NOTICE 'first subblock: %', fee_2025;
    END;
    BEGIN
        RAISE NOTICE 'second subblock: %', fee_2025;
    END;
END rental_report $$;

NOTICE:  first subblock: 369.00
ERROR:  column "fee_2025" does not exist
LINE 1: fee_2025
        ^
QUERY:  fee_2025
CONTEXT:  PL/pgSQL function inline_code_block line 14 at RAISE

fee_2025 does not exist anymore after the first subblock ends.
*/

-- fixed: declaration moved to the outer block, both subblocks see it
DO $$
<<rental_report>>
DECLARE
    fee_total NUMERIC;
    fee_2025  NUMERIC;
BEGIN
    SELECT SUM(fee) INTO fee_total FROM rentals;
    BEGIN
        SELECT SUM(fee) INTO fee_2025 FROM rentals WHERE start_date >= DATE '2025-01-01';
        RAISE NOTICE 'first subblock: %', fee_2025;
    END;
    BEGIN
        RAISE NOTICE 'second subblock: %', fee_2025;
    END;
END rental_report $$;
-- NOTICE:  first subblock: 369.00
-- NOTICE:  second subblock: 369.00

-- Exercise 6.4
CREATE OR REPLACE FUNCTION fee_split(p_from_date DATE,
                                     OUT before_total NUMERIC,
                                     OUT after_total NUMERIC) AS $$
BEGIN
    SELECT COALESCE(SUM(fee), 0) INTO before_total FROM rentals WHERE start_date <  p_from_date;
    SELECT COALESCE(SUM(fee), 0) INTO after_total  FROM rentals WHERE start_date >= p_from_date;
END; $$ LANGUAGE plpgsql;

SELECT * FROM fee_split(DATE '2025-01-01');
-- before_total | after_total
--       252.50 |      369.00

-- check: parts add up to the whole table
SELECT f.before_total + f.after_total AS sum_of_parts,
       (SELECT SUM(fee) FROM rentals) AS table_total
FROM fee_split(DATE '2025-01-01') f;
-- sum_of_parts | table_total
--       621.50 |      621.50


-- ==================== PART 7: PRACTICAL ====================

-- Exercise 7.1
CREATE OR REPLACE FUNCTION station_load(p_station_id INT,
                                        OUT bikes_parked INT,
                                        OUT capacity_pct NUMERIC) AS $$
DECLARE
    v_capacity INT;
BEGIN
    SELECT capacity INTO v_capacity FROM stations WHERE station_id = p_station_id;
    SELECT COUNT(*) INTO bikes_parked FROM bikes WHERE station_id = p_station_id;

    -- capacity 0: percentage has no meaning, so NULL instead of division by zero
    IF v_capacity IS NULL OR v_capacity = 0 THEN
        capacity_pct := NULL;
    ELSE
        capacity_pct := ROUND(bikes_parked * 100.0 / v_capacity, 1);
    END IF;
END; $$ LANGUAGE plpgsql;

SELECT s.station_id, s.station_name, l.*
FROM stations s, LATERAL station_load(s.station_id) l;
-- station_id | station_name | bikes_parked | capacity_pct
--         10 | Central Park |            3 |         75.0
--         20 | Riverside    |            2 |         66.7
--         30 | Expo Gate    |            2 |         40.0
--         40 | Old Town     |            1 |         50.0
--         50 | Depot        |            0 |         NULL
/*
I return NULL for Depot. 0% would be wrong (it means "empty but has space"),
and 100% would mean "full". With capacity 0 the percentage is just undefined,
and NULL is how SQL says "no value".
*/

-- Exercise 7.2
CREATE OR REPLACE FUNCTION top_members(p_limit INT DEFAULT 3)
RETURNS TABLE (t_name VARCHAR, t_rentals INT, t_spent NUMERIC) AS $$
BEGIN
    RETURN QUERY
    SELECT m.full_name, COUNT(r.rental_id)::INT, COALESCE(SUM(r.fee), 0)
    FROM members m
    LEFT JOIN rentals r ON r.member_id = m.member_id
    GROUP BY m.member_id, m.full_name
    ORDER BY 3 DESC, m.member_id
    LIMIT p_limit;
END; $$ LANGUAGE plpgsql;

SELECT * FROM top_members();
-- t_name         | t_rentals | t_spent
-- Marta Kowalski |         5 |  164.75
-- Chen Wei       |         4 |  139.25
-- Daniyar Serik  |         4 |  138.00

SELECT * FROM top_members(6);
-- t_name          | t_rentals | t_spent
-- Marta Kowalski  |         5 |  164.75
-- Chen Wei        |         4 |  139.25
-- Daniyar Serik   |         4 |  138.00
-- Aisha Nurlanova |         5 |   98.50
-- Omar Haddad     |         4 |   81.00
-- Elena Petrova   |         0 |       0
/*
Q: Aisha Nurlanova has 5 rentals but is 4th, below Chen and Daniyar with 4.
   Not a bug: the ranking is by money spent, not by number of rentals. Her rentals
   were cheaper bikes, and rental 19 is still open with fee NULL, so it adds nothing.
*/

-- Exercise 7.3
CREATE OR REPLACE FUNCTION rental_invoice(p_rental_id INT)
RETURNS TABLE (i_member VARCHAR, i_model VARCHAR, i_days INT, i_amount NUMERIC, i_status VARCHAR) AS $$
BEGIN
    RETURN QUERY
    SELECT m.full_name,
           b.model,
           COALESCE(r.end_date, CURRENT_DATE) - r.start_date,
           ROUND((COALESCE(r.end_date, CURRENT_DATE) - r.start_date) * b.daily_rate, 2),
           (CASE WHEN r.end_date IS NULL THEN 'OPEN' ELSE 'CLOSED' END)::VARCHAR
    FROM rentals r
    JOIN members m ON m.member_id = r.member_id
    JOIN bikes b   ON b.bike_id = r.bike_id
    WHERE r.rental_id = p_rental_id;
END; $$ LANGUAGE plpgsql;

SELECT * FROM rental_invoice(11);
-- i_member       | i_model     | i_days | i_amount | i_status
-- Marta Kowalski | Road Sprint |      8 |    74.00 | CLOSED

SELECT * FROM rental_invoice(19);
-- (run on 2026-11-25)
-- i_member        | i_model      | i_days | i_amount | i_status
-- Aisha Nurlanova | City Cruiser |    411 |  1849.50 | OPEN
/*
Q: Rental 11: 8 days * 9.25 = 74.00, same as the stored fee. Yes, it matches.
   Rental 19 is open, so days are counted up to CURRENT_DATE, which changes every day,
   so the amount grows every day.
   Such a function can NOT be IMMUTABLE - immutable means same input always gives the
   same result forever. Because of CURRENT_DATE (and reading tables) it is at most STABLE
   (same result inside one statement/transaction).
*/

-- Exercise 7.4
CREATE OR REPLACE FUNCTION city_report(p_city VARCHAR)
RETURNS TABLE (c_members INT, c_rentals INT, c_revenue NUMERIC) AS $$
BEGIN
    RETURN QUERY
    SELECT COUNT(DISTINCT m.member_id)::INT, COUNT(r.rental_id)::INT, COALESCE(SUM(r.fee), 0)
    FROM members m
    LEFT JOIN rentals r ON r.member_id = m.member_id
    WHERE m.city = p_city;
END; $$ LANGUAGE plpgsql;

-- overloaded: only rentals from p_from_date, condition in ON
CREATE OR REPLACE FUNCTION city_report(p_city VARCHAR, p_from_date DATE)
RETURNS TABLE (c_members INT, c_rentals INT, c_revenue NUMERIC) AS $$
BEGIN
    RETURN QUERY
    SELECT COUNT(DISTINCT m.member_id)::INT, COUNT(r.rental_id)::INT, COALESCE(SUM(r.fee), 0)
    FROM members m
    LEFT JOIN rentals r ON r.member_id = m.member_id
                       AND r.start_date >= p_from_date
    WHERE m.city = p_city;
END; $$ LANGUAGE plpgsql;

SELECT * FROM city_report('Almaty');
-- c_members | c_rentals | c_revenue
--         3 |         9 |    236.50

SELECT * FROM city_report('Almaty', DATE '2025-01-01');
-- c_members | c_rentals | c_revenue
--         3 |         5 |    135.50

-- same thing with the date in WHERE instead of ON (for comparison)
SELECT COUNT(DISTINCT m.member_id) AS c_members, COUNT(r.rental_id) AS c_rentals
FROM members m
LEFT JOIN rentals r ON r.member_id = m.member_id
WHERE m.city = 'Almaty'
  AND r.start_date >= DATE '2025-01-01';
-- c_members | c_rentals
--         2 |         5
/*
Q: The date condition belongs in ON.
   With ON: Almaty has 3 members (Elena with no rentals is still counted).
   With WHERE: only 2 members, because Elena's row has r.start_date = NULL after the
   LEFT JOIN, NULL >= date is not true, so WHERE removes her and the LEFT JOIN works
   like an INNER JOIN.
*/


-- ==================== LAB QUESTIONS ====================
/*
1. Name is just the function name (total_fees). Signature is the name + the list of
   argument types (total_fees(integer, date)). Because of overloading many functions can
   have the same name, so DROP needs the argument types to know which one to delete.

2. $$ marks where the body starts and ends, so I don't have to escape single quotes inside.
   Without it every ' must be doubled:
     ... AS 'BEGIN RETURN ''Status: '' || p_status || ''!''; END;' ...
   With $$:
     ... AS $$ BEGIN RETURN 'Status: ' || p_status || '!'; END; $$ ...

3. Several OUT parameters - when the function returns exactly ONE row with a few values
   (member_stats, fee_split). RETURNS TABLE - when it returns MANY rows
   (find_bikes, member_history, top_members).

4. VARIADIC takes all the remaining arguments. If f(VARIADIC a NUMERIC[], b NUMERIC) was
   allowed, the call f(1, 2, 3) could mean a = {1,2} and b = 3, or a = {1,2,3} and b missing.
   PostgreSQL could not decide, so VARIADIC must be the last one.

5. RETURN gives back one value and ends the function. RETURN QUERY adds all rows of a
   query to the result set of a table-returning function (and the function continues
   until the END or a plain RETURN).

6. A default makes the function accept fewer arguments. If another function with the same
   name already accepts exactly that shorter list (like total_fees(INT) in 4.3), the old
   call now matches two functions and becomes "not unique". In production: don't overload
   names with defaults, use different names, or DROP the old version in the same migration,
   and check existing calls before deploying.

7. When the subblock ends, its variables are gone - they can't be used after END.
   The outer variable with the same name was never changed. To read a shadowed outer
   variable from inside the subblock, use the outer block's label: label.variable.

8. Advantage: one rule in one place, every application uses it the same way, and it runs
   next to the data (fewer round trips).
   Disadvantage: harder to version-control, test and debug, it's PostgreSQL-specific, and
   it puts more load on the database server.

9. Trusted (PL/pgSQL) cannot access anything outside the database (files, network), so
   ordinary users can create functions in it. Untrusted (PL/Python) can access the OS,
   so only a superuser can create functions in it.

10. CREATE OR REPLACE can't change the argument types. With different types it doesn't
    replace anything - it creates a NEW overloaded function and the old one is still there.
    Problems: two versions exist, old calls still use the old (maybe wrong) logic, and
    calls can become ambiguous like in 4.3.
*/

SET search_path TO public;
