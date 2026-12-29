-- Harbor Rentals with 36 more shops and ten years of rentals, for
-- chapters 24 to 27 of the book.
--
-- Run harbor.sql first, and then this script. In psql:
--
--   \i harbor.sql
--   \i big-harbor.sql
--
-- It takes less than a minute on most computers, and needs about 500 MB
-- on the disk. To get rid of the big data again, run harbor.sql.
--
-- The rows of the small database stay as they are. All others are
-- calculated from their numbers, so everybody gets the same data.
-- In the data, today is 30 June 2026.

SELECT current_database() = 'harbor' AS in_harbor \gset
\if :in_harbor
\else
  \echo 'Nothing was changed: this script only runs in a database named harbor.'
  \quit
\endif

SELECT COUNT(*) = 5 AS is_ready
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_name IN ('branch', 'customer', 'item', 'rental', 'event_log')
\gset
\if :is_ready
SELECT (SELECT COUNT(*) FROM branch) = 4
   AND (SELECT COUNT(*) FROM customer) = 15
   AND (SELECT COUNT(*) FROM item) = 25
   AND (SELECT COUNT(*) FROM rental) = 48
   AND (SELECT COUNT(*) FROM event_log) = 20 AS is_ready \gset
\endif
\if :is_ready
\else
  \echo 'Nothing was changed: run harbor.sql first, and then this script.'
  \quit
\endif

\set ON_ERROR_STOP on
\set QUIET on
\echo 'Adding 36 shops and ten years of rentals. Please wait...'

-- Plans are easier to read if one process does all the work. This is
-- for every new connection to this database; harbor.sql takes it back.
ALTER DATABASE harbor SET max_parallel_workers_per_gather = 0;
ALTER DATABASE harbor SET max_parallel_maintenance_workers = 0;
SET max_parallel_workers_per_gather = 0;
SET max_parallel_maintenance_workers = 0;

START TRANSACTION;

-- The foreign keys of the four large tables are taken away, and added
-- again at the end. Checking all rows at once is much faster than
-- checking them one by one.
ALTER TABLE rental
  DROP CONSTRAINT rental_customer_id_fkey,
  DROP CONSTRAINT rental_item_id_fkey,
  DROP CONSTRAINT rental_employee_id_fkey;
ALTER TABLE payment DROP CONSTRAINT payment_rental_id_fkey;
ALTER TABLE maintenance DROP CONSTRAINT maintenance_item_id_fkey;
ALTER TABLE event_log DROP CONSTRAINT event_log_customer_id_fkey;

-- A number from 0 to size - 1 that looks like chance, but is always the
-- same for the same n and the same purpose.
CREATE FUNCTION pg_temp.pick(n bigint, purpose integer, size integer)
RETURNS integer
IMMUTABLE
RETURN CAST((hashint8extended(n, purpose) & 9007199254740991) % size
            AS integer);

---------------------------------------------------------------------
-- Branches 5 to 40, and nine employees for each of them
---------------------------------------------------------------------

INSERT INTO branch (name, city, phone, opened_on)
SELECT v.city || ' ' || v.place, v.city,
       '555-' || LPAD(CAST(1000 + v.n AS text), 4, '0'),
       DATE '2009-03-02' + CAST(v.n * 70 AS integer)
FROM (
  SELECT t.n, t.city,
         (ARRAY['Harbor', 'Market', 'Bridge', 'Station'])[1 + t.n % 4]
           AS place
  FROM unnest(ARRAY[
    'Alderbay', 'Birchport', 'Coldwater', 'Dunmere', 'Eastcliff',
    'Farhaven', 'Gullwick', 'Hartsea', 'Inverlea', 'Juniper Bay',
    'Kingsferry', 'Larkmouth', 'Marshgate', 'Northsand', 'Oysterford',
    'Pebble Cove', 'Quarrybank', 'Redcliff', 'Saltmarsh', 'Ternwick',
    'Underhill', 'Vantry', 'Whitesands', 'Yarrowby', 'Ashmouth',
    'Bellhaven', 'Cranport', 'Driftwood', 'Elmshore', 'Foxbridge',
    'Greywater', 'Heronsea', 'Ivybank', 'Kelpton', 'Longstrand',
    'Mossbay']) WITH ORDINALITY AS t (city, n)
) AS v
ORDER BY v.n;

CREATE TEMPORARY TABLE first_name ON COMMIT DROP AS
SELECT CAST(t.n - 1 AS integer) AS n, t.name
FROM unnest(ARRAY[
  'Adam', 'Aisha', 'Anna', 'Bruno', 'Carla', 'Chen', 'Clara', 'David',
  'Diana', 'Elena', 'Emil', 'Fatima', 'Felix', 'Greta', 'Hana', 'Hugo',
  'Ines', 'Ivan', 'Jana', 'Joel', 'Karim', 'Lara', 'Lena', 'Luis',
  'Maria', 'Mark', 'Mei', 'Milan', 'Nina', 'Noah', 'Olga', 'Oscar',
  'Paula', 'Pavel', 'Rita', 'Samir', 'Sara', 'Simon', 'Tara', 'Yusuf'
]) WITH ORDINALITY AS t (name, n);

CREATE TEMPORARY TABLE last_name ON COMMIT DROP AS
SELECT CAST(t.n - 1 AS integer) AS n, t.name
FROM unnest(ARRAY[
  'Abbott', 'Adeyemi', 'Baker', 'Barros', 'Becker', 'Bianchi',
  'Brandt', 'Castillo', 'Cooper', 'Costa', 'Dahl', 'Delgado',
  'Dimitrov', 'Evans', 'Farrell', 'Ferrari', 'Fischer', 'Garcia',
  'Gruber', 'Haddad', 'Hansen', 'Holm', 'Ibrahim', 'Ionescu',
  'Jensen', 'Kaya', 'Kelly', 'Klein', 'Kovacs', 'Larsen', 'Lopez',
  'Marino', 'Meyer', 'Mills', 'Moreau', 'Murphy', 'Nagy', 'Nowak',
  'Okafor', 'Olsen', 'Owusu', 'Park', 'Patel', 'Peters', 'Petrov',
  'Quinn', 'Ramos', 'Reid', 'Rossi', 'Santos', 'Sato', 'Schmidt',
  'Silva', 'Singh', 'Suzuki', 'Tanaka', 'Varga', 'Weber', 'Wright',
  'Young'
]) WITH ORDINALITY AS t (name, n);

-- Place 0 is the manager, 1 to 6 are rental agents, 7 and 8 technicians.
INSERT INTO employee
  (branch_id, manager_id, name, job_title, hired_on, salary)
SELECT b.branch_id,
       CASE WHEN s.place = 0 THEN 1
            ELSE 11 + (b.branch_id - 5) * 9 END,
       f.name || ' ' || l.name,
       CASE WHEN s.place = 0 THEN 'Branch manager'
            WHEN s.place < 7 THEN 'Rental agent'
            ELSE 'Technician' END,
       DATE '2016-06-27' - 7 * pg_temp.pick(s.n, 1, 20),
       CASE WHEN s.place = 0 THEN 4000 ELSE 2600 END
         + 50 * pg_temp.pick(s.n, 2, 12)
FROM branch AS b
CROSS JOIN LATERAL (
  SELECT p.place, (b.branch_id - 5) * 9 + p.place AS n
  FROM generate_series(0, 8) AS p (place)
) AS s
JOIN first_name AS f ON f.n = pg_temp.pick(s.n, 3, 40)
JOIN last_name AS l ON l.n = pg_temp.pick(s.n, 4, 60)
WHERE b.branch_id > 4
ORDER BY s.n;

---------------------------------------------------------------------
-- Customers 16 to 100000, in the order in which they registered
---------------------------------------------------------------------

-- The first 5000 are older than the rentals. Customer n lives in the
-- town of branch 5 + n % 36.
INSERT INTO customer (kind, name, email, phone, city, registered_on)
SELECT CASE WHEN c.is_company THEN 'company' ELSE 'person' END,
       CASE WHEN c.is_company
            THEN l.name || (ARRAY[' Builders', ' Gardens', ' Homes',
                                  ' Hotel'])[1 + pg_temp.pick(c.n, 6, 4)]
            ELSE f.name || ' ' || l.name END,
       CASE WHEN pg_temp.pick(c.n, 7, 25) > 0
            THEN CASE WHEN c.is_company THEN 'office'
                      ELSE LOWER(f.name) END
                 || '.' || LOWER(l.name) || c.n || '@example.com' END,
       CASE WHEN pg_temp.pick(c.n, 8, 12) > 0
            THEN '555-' || LPAD(CAST(c.n AS text), 6, '0') END,
       b.city,
       CASE WHEN c.n <= 5015
            THEN DATE '2012-01-02' + CAST(c.n / 3.2 AS integer)
            ELSE DATE '2016-07-01'
                 + CAST((c.n - 5015) / 26.03 AS integer) END
FROM (
  SELECT g.n, pg_temp.pick(g.n, 5, 12) = 0 AS is_company
  FROM generate_series(16, 100000) AS g (n)
) AS c
JOIN first_name AS f ON f.n = pg_temp.pick(c.n, 3, 40)
JOIN last_name AS l ON l.n = pg_temp.pick(c.n, 4, 60)
JOIN branch AS b ON b.branch_id = 5 + c.n % 36
ORDER BY c.n;

---------------------------------------------------------------------
-- Tools 26 to 8040, and what the products cost before 2025
---------------------------------------------------------------------

INSERT INTO price_history
SELECT p.product_id, v.valid_from, v.valid_to,
       CEILING(p.daily_rate * v.share * 2) / 2
FROM (SELECT ph.product_id, ph.daily_rate
      FROM price_history AS ph
      WHERE ph.valid_from = DATE '2025-01-01') AS p
CROSS JOIN (VALUES
  (DATE '2016-07-01', DATE '2020-01-01', 0.8),
  (DATE '2020-01-01', DATE '2025-01-01', 0.9)
) AS v (valid_from, valid_to, share)
ORDER BY p.product_id, v.valid_from;

INSERT INTO item
  (product_id, branch_id, serial_number, item_condition,
   purchased_on, purchase_price)
SELECT i.product_id, 5 + i.n % 36,
       'CT-' || LPAD(CAST(i.product_id AS text), 2, '0')
         || '-' || LPAD(CAST(i.n AS text), 5, '0'),
       CASE WHEN i.purchased_on > DATE '2026-01-01' THEN 'new'
            WHEN pg_temp.pick(i.n, 11, 5) = 0 THEN 'worn'
            ELSE 'good' END,
       i.purchased_on,
       p.daily_rate * 25 + pg_temp.pick(i.n, 12, 200)
FROM (
  SELECT g.n, 1 + pg_temp.pick(g.n, 13, 15) AS product_id,
         CASE WHEN pg_temp.pick(g.n, 14, 5) = 0
              THEN DATE '2016-06-30' - pg_temp.pick(g.n, 15, 60)
              ELSE DATE '2016-07-01' + pg_temp.pick(g.n, 15, 3560)
         END AS purchased_on
  FROM generate_series(26, 8040) AS g (n)
) AS i
JOIN product AS p ON p.product_id = i.product_id
ORDER BY i.n;

---------------------------------------------------------------------
-- Rentals 49 to 1000000
---------------------------------------------------------------------

-- Each tool has a turn every 18 days. In a turn, it is out for one to
-- eight days, and comes back before the last day of the turn. On that
-- last day, it may go to the workshop. For a few tools, the turns end
-- early: one in 41 is still out although it should be back, and one in
-- 101 is in the workshop now.
CREATE TEMPORARY TABLE turn ON COMMIT DROP AS
SELECT t.item_id, t.branch_id, t.product_id, t.key, t.last_day,
       t.start_date,
       t.start_date + 1 + LEAST(pg_temp.pick(t.key, 22, 8),
                                pg_temp.pick(t.key, 24, 8)) AS end_date,
       t.first_day + 18 >= t.stop_day AND t.item_id % 41 = 7 AS is_late,
       t.first_day + 18 >= t.stop_day AND t.item_id % 101 = 33
         AS is_in_workshop
FROM (
  SELECT i.item_id, i.branch_id, i.product_id, k.key, d.first_day,
         d.first_day + 17 AS last_day,
         d.first_day + pg_temp.pick(k.key, 21, 9) AS start_date,
         CASE WHEN i.item_id % 41 = 7 OR i.item_id % 101 = 33
              THEN DATE '2026-05-20' + pg_temp.pick(i.item_id, 29, 23)
              ELSE DATE '2026-07-20' END AS stop_day
  FROM item AS i
  CROSS JOIN generate_series(0, 204) AS g (n)
  CROSS JOIN LATERAL (VALUES (
    CAST(i.item_id * 1000 + g.n AS bigint))) AS k (key)
  CROSS JOIN LATERAL (VALUES (
    DATE '2016-06-20' + pg_temp.pick(i.item_id, 20, 18) + 18 * g.n
  )) AS d (first_day)
  WHERE i.item_id > 25
    AND d.first_day >= DATE '2016-07-01'
    AND d.first_day >= i.purchased_on
) AS t
WHERE t.first_day < t.stop_day;

INSERT INTO rental
  (customer_id, item_id, employee_id, start_date, end_date,
   returned_on, daily_rate)
SELECT -- somebody who lives in the town and has registered before
       16 + (t.branch_id - 5 + 20) % 36
          + 36 * pg_temp.pick(t.key, 25, CAST(
              (4900 + (GREATEST(LEAST(t.start_date, DATE '2026-06-30'),
                                DATE '2016-07-02')
                       - DATE '2016-07-02') * 26.03) / 36 AS integer)),
       t.item_id,
       -- more and more people book on the website
       CASE WHEN pg_temp.pick(t.key, 26, 10000)
                 >= (t.start_date - DATE '2016-07-01') * 1.4
            THEN 12 + (t.branch_id - 5) * 9
                    + pg_temp.pick(t.key, 27, 6) END,
       t.start_date, t.end_date,
       CASE WHEN t.back < DATE '2026-07-01' AND NOT t.is_late
            THEN t.back END,
       ph.daily_rate
FROM (
  SELECT tu.*,
         tu.end_date + COALESCE((ARRAY[1, 1, 1, -1, -1])[
           1 + pg_temp.pick(tu.key, 23, 60)], 0) AS back
  FROM turn AS tu
  ORDER BY tu.start_date DESC, tu.item_id DESC
  FETCH FIRST 999952 ROWS ONLY
) AS t
JOIN price_history AS ph
  ON ph.product_id = t.product_id
 AND t.start_date >= ph.valid_from
 AND (t.start_date < ph.valid_to OR ph.valid_to IS NULL)
ORDER BY t.start_date, t.item_id;

---------------------------------------------------------------------
-- Payments and the workshop
---------------------------------------------------------------------

-- Who books on the website pays at once by card, all others when the
-- tool comes back. One in 400 has not paid.
INSERT INTO payment (rental_id, paid_on, amount, payment_method)
SELECT r.rental_id, r.paid_on,
       r.daily_rate * (GREATEST(r.end_date, r.returned_on)
                       - r.start_date),
       CASE WHEN r.employee_id IS NULL
              OR pg_temp.pick(r.rental_id, 32, 10) < 5 THEN 'card'
            WHEN pg_temp.pick(r.rental_id, 32, 10) < 8 THEN 'cash'
            ELSE 'transfer' END
FROM (
  SELECT ren.*,
         CASE WHEN ren.employee_id IS NULL
              THEN ren.start_date - 1 ELSE ren.returned_on END AS paid_on
  FROM rental AS ren
  WHERE ren.rental_id > 48
) AS r
WHERE r.paid_on <= DATE '2026-06-30'
  AND pg_temp.pick(r.rental_id, 31, 400) > 0
ORDER BY r.paid_on, r.rental_id;

INSERT INTO maintenance
  (item_id, kind, started_on, finished_on, cost, notes)
SELECT m.item_id,
       CASE WHEN m.luck < 5 THEN 'inspection' ELSE 'repair' END,
       m.last_day,
       CASE WHEN NOT m.is_in_workshop THEN m.last_day END,
       CASE WHEN NOT m.is_in_workshop
            THEN CASE WHEN m.luck < 5 THEN 25 ELSE 40 END
                   + pg_temp.pick(m.key, 34, 400) * 0.25 END,
       CASE WHEN m.is_in_workshop THEN 'Waiting for parts'
            ELSE (ARRAY['Cable replaced', 'Blade sharpened',
                        'New battery', 'Switch replaced',
                        'New drive belt'])[m.luck - 4] END
FROM (
  SELECT tu.*, pg_temp.pick(tu.key, 33, 10) AS luck
  FROM turn AS tu
  WHERE tu.last_day < DATE '2026-06-30'
    AND NOT tu.is_late
    AND (tu.is_in_workshop OR pg_temp.pick(tu.key, 35, 40) = 0)
) AS m
ORDER BY m.last_day, m.item_id;

---------------------------------------------------------------------
-- One year of the website: events 21 to 2000000
---------------------------------------------------------------------

INSERT INTO event_log (happened_at, event_type, customer_id, details)
SELECT e.happened_at, e.event_type,
       CASE WHEN e.event_type IN ('login', 'logout', 'booking')
              OR pg_temp.pick(e.n, 43, 10) < 5
            THEN 1 + pg_temp.pick(e.n, 44, 100000) END,
       CASE e.event_type
         WHEN 'view' THEN jsonb_build_object(
           'product_id', 1 + pg_temp.pick(e.n, 45, 16))
         WHEN 'search' THEN jsonb_build_object(
           'text', CASE WHEN pg_temp.pick(e.n, 46, 5000) = 0
                        THEN 'wood chipper'
                        ELSE (ARRAY['drill', 'sander', 'ladder',
                          'scaffold', 'mixer', 'saw', 'jigsaw',
                          'pressure washer', 'leaf blower',
                          'tile cutter', 'hammer drill', 'digger',
                          'carpet cleaner', 'hedge trimmer',
                          'floor sander', 'compactor', 'generator',
                          'heater', 'van', 'lawn mower'])[
                          1 + pg_temp.pick(e.n, 47, 20)] END,
           'results', pg_temp.pick(e.n, 48, 4))
         WHEN 'login' THEN jsonb_build_object(
           'device', (ARRAY['phone', 'phone', 'desktop', 'tablet'])[
                       1 + pg_temp.pick(e.n, 49, 4)])
         WHEN 'booking' THEN jsonb_build_object(
           'product_id', 1 + pg_temp.pick(e.n, 45, 15),
           'days', 1 + pg_temp.pick(e.n, 50, 8))
         WHEN 'error' THEN CASE
           WHEN pg_temp.pick(e.n, 51, 40) = 0
           THEN jsonb_build_object(
             'code', 500, 'message', 'mail server timeout')
           WHEN pg_temp.pick(e.n, 51, 40) < 25
           THEN jsonb_build_object(
             'code', 404, 'message', 'page not found')
           ELSE jsonb_build_object(
             'code', 409, 'message', 'no items available') END
       END
FROM (
  SELECT g.n,
         TIMESTAMPTZ '2025-07-01 00:00:00+00'
           + make_interval(secs => CAST(
               g.n * 15.755 + pg_temp.pick(g.n, 41, 15) AS integer))
           AS happened_at,
         CASE WHEN w.luck < 600 THEN 'view'
              WHEN w.luck < 800 THEN 'search'
              WHEN w.luck < 900 THEN 'login'
              WHEN w.luck < 945 THEN 'booking'
              WHEN w.luck < 990 THEN 'logout'
              ELSE 'error' END AS event_type
  FROM generate_series(CAST(1 AS bigint), 1999980) AS g (n)
  CROSS JOIN LATERAL (
    VALUES (pg_temp.pick(g.n, 42, 1000))) AS w (luck)
) AS e
ORDER BY e.n;

---------------------------------------------------------------------
-- The foreign keys again
---------------------------------------------------------------------

ALTER TABLE rental
  ADD CONSTRAINT rental_customer_id_fkey
    FOREIGN KEY (customer_id) REFERENCES customer,
  ADD CONSTRAINT rental_item_id_fkey
    FOREIGN KEY (item_id) REFERENCES item,
  ADD CONSTRAINT rental_employee_id_fkey
    FOREIGN KEY (employee_id) REFERENCES employee;
ALTER TABLE payment ADD CONSTRAINT payment_rental_id_fkey
  FOREIGN KEY (rental_id) REFERENCES rental;
ALTER TABLE maintenance ADD CONSTRAINT maintenance_item_id_fkey
  FOREIGN KEY (item_id) REFERENCES item;
ALTER TABLE event_log ADD CONSTRAINT event_log_customer_id_fkey
  FOREIGN KEY (customer_id) REFERENCES customer;

COMMIT;

DROP FUNCTION pg_temp.pick;

-- Tidy up, and count what is in the columns (chapters 25 and 26).
VACUUM (ANALYZE);

\set QUIET off
\unset ON_ERROR_STOP
\echo 'Done. 40 shops, 1000000 rentals and 2000000 events are ready.'
