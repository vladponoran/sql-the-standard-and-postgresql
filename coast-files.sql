-- The files of Coast Tools, for chapter 26 of the book.
--
-- Run harbor.sql and big-harbor.sql first, and then this script. In
-- psql:
--
--   \i harbor.sql
--   \i big-harbor.sql
--   \i coast-files.sql
--
-- It writes five files, about 110 MB in all, into the folder in which
-- you have started psql, and changes nothing in the database. The files
-- look as if they came from another program: they have other names for
-- the columns, other numbers, and a few mistakes. You can delete them
-- when you have finished the chapter.

SELECT current_database() = 'harbor' AS in_harbor \gset
\if :in_harbor
\else
  \echo 'No file was written: this script only runs in a database named harbor.'
  \quit
\endif

SELECT COUNT(*) = 1 AS is_ready
FROM information_schema.tables
WHERE table_schema = 'public' AND table_name = 'rental' \gset
\if :is_ready
SELECT COUNT(*) = 1000000 AS is_ready FROM rental \gset
\endif
\if :is_ready
\else
  \echo 'No file was written: run harbor.sql and big-harbor.sql first.'
  \quit
\endif

\set ON_ERROR_STOP on
\set QUIET on
\echo 'Writing the files of Coast Tools. Please wait...'

COPY (
  SELECT b.name AS shop, b.city AS town, b.phone, b.opened_on
  FROM branch AS b
  WHERE b.branch_id > 4
  ORDER BY b.branch_id
) TO STDOUT (FORMAT csv, HEADER) \g ct-shops.csv

COPY (
  SELECT i.serial_number AS tool_no, p.name AS product,
         b.name AS shop, i.item_condition AS state,
         i.purchased_on AS bought_on, i.purchase_price AS price
  FROM item AS i
  JOIN product AS p ON p.product_id = i.product_id
  JOIN branch AS b ON b.branch_id = i.branch_id
  WHERE i.item_id > 25
  ORDER BY i.item_id
) TO STDOUT (FORMAT csv, HEADER) \g ct-tools.csv

-- Three customers of Harbor Rentals are customers of Coast Tools too.
COPY (
  SELECT c.customer_id - 15 AS customer_no,
         COALESCE(k.name, c.name) AS name,
         COALESCE(k.email, c.email) AS email, c.phone,
         c.city AS town, c.registered_on AS since,
         CASE COALESCE(k.kind, c.kind)
           WHEN 'company' THEN 'yes' ELSE 'no' END AS is_company
  FROM customer AS c
  LEFT JOIN (VALUES
    (20016, 'Alice Moreno', 'alice.moreno@example.com', 'person'),
    (40016, 'Nadia Osman', 'nadia.osman@example.com', 'person'),
    (60016, 'Baxter Builders', 'office@baxter.example', 'company')
  ) AS k (customer_id, name, email, kind)
    ON k.customer_id = c.customer_id
  WHERE c.customer_id > 15
  ORDER BY c.customer_id
) TO STDOUT (FORMAT csv, HEADER) \g ct-clients.csv

-- Four lines are there twice, and two have their dates the wrong way
-- round. The old program writes 0000-00-00 for "not yet".
COPY (
  SELECT r.rental_id - 48 AS contract_no,
         r.customer_id - 15 AS customer_no,
         i.serial_number AS tool_no,
         CASE WHEN r.employee_id IS NULL THEN 'web' ELSE 'shop' END
           AS booked_in,
         CASE WHEN r.rental_id IN (300048, 700048)
              THEN r.end_date ELSE r.start_date END AS from_date,
         CASE WHEN r.rental_id IN (300048, 700048)
              THEN r.start_date ELSE r.end_date END AS to_date,
         COALESCE(CAST(r.returned_on AS text), '0000-00-00')
           AS back_on,
         r.daily_rate AS day_rate
  FROM rental AS r
  JOIN item AS i ON i.item_id = r.item_id
  CROSS JOIN LATERAL generate_series(1,
    CASE WHEN r.rental_id BETWEEN 500049 AND 500052
         THEN 2 ELSE 1 END) AS g (n)
  WHERE r.rental_id > 48
  ORDER BY r.rental_id
) TO STDOUT (FORMAT csv, HEADER) \g ct-rentals.csv

-- Three payments belong to contracts that do not exist.
COPY (
  SELECT CASE WHEN pay.payment_id IN (250000, 500000, 750000)
              THEN pay.rental_id + 1000000
              ELSE pay.rental_id - 48 END AS contract_no,
         pay.paid_on, pay.amount, pay.payment_method AS paid_by
  FROM payment AS pay
  WHERE pay.rental_id > 48
  ORDER BY pay.payment_id
) TO STDOUT (FORMAT csv, HEADER) \g ct-payments.csv

\set QUIET off
\unset ON_ERROR_STOP
\echo 'Done. There are five files, ct-shops.csv and four others.'
