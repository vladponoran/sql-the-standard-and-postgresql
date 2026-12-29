-- The workshop tables of chapter 13, in the database harbor.
--
-- Run harbor.sql first, and then this script. In psql:
--
--   \i harbor.sql
--   \i workshop.sql
--
-- To get rid of the tables again, run harbor.sql.
--
-- In the data, today is 30 June 2026.

SELECT current_database() = 'harbor' AS in_harbor \gset
\if :in_harbor
\else
  \echo 'Nothing was changed: this script only runs in a database named harbor.'
  \quit
\endif

SELECT EXISTS (
         SELECT * FROM information_schema.tables
         WHERE table_schema = 'public' AND table_name = 'maintenance')
   AND NOT EXISTS (
         SELECT * FROM information_schema.columns
         WHERE table_schema = 'public'
           AND (table_name IN ('supplier', 'part', 'part_fit', 'part_used')
                OR (table_name = 'maintenance'
                    AND column_name IN ('technician_id', 'hours'))))
       AS is_ready \gset
\if :is_ready
\else
  \echo 'Nothing was changed: run harbor.sql first, and then this script.'
  \quit
\endif

\set ON_ERROR_STOP on
\set QUIET on

START TRANSACTION;

CREATE TABLE supplier (
    supplier_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name        varchar(60) NOT NULL UNIQUE,
    phone       varchar(20)
);

-- A part number is given by the supplier. unit_price is the price today.
CREATE TABLE part (
    part_id     integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    supplier_id integer NOT NULL REFERENCES supplier,
    part_no     varchar(10) NOT NULL,
    name        varchar(40) NOT NULL,
    unit_price  numeric(8,2) NOT NULL CHECK (unit_price > 0),
    UNIQUE (supplier_id, part_no)
);

CREATE TABLE part_fit (
    part_id     integer NOT NULL REFERENCES part ON DELETE CASCADE,
    product_id  integer NOT NULL REFERENCES product,
    PRIMARY KEY (part_id, product_id)
);

CREATE TABLE part_used (
    maintenance_id integer NOT NULL REFERENCES maintenance,
    part_id     integer NOT NULL REFERENCES part,
    quantity    integer NOT NULL CHECK (quantity > 0),
    unit_price  numeric(8,2) NOT NULL CHECK (unit_price > 0),
    PRIMARY KEY (maintenance_id, part_id)
);

-- Both are empty while the work is going on.
ALTER TABLE maintenance
    ADD COLUMN technician_id integer REFERENCES employee (employee_id),
    ADD COLUMN hours numeric(4,2) CHECK (hours > 0);

COMMENT ON TABLE part_fit IS
    'One row is: this part can be used in this product.';
COMMENT ON COLUMN part_used.unit_price IS
    'Price of one piece on the day of the job, not today.';

INSERT INTO supplier (name, phone)
VALUES ('Dockside Supply', '555-0152'),
       ('Greenway Tools', '555-0170'),
       ('Rapid Parts', '555-0149');

INSERT INTO part (supplier_id, part_no, name, unit_price)
VALUES (3, 'BR-03', 'Bearing', 17.00),
       (3, 'DB-78', 'Drum belt', 38.00),
       (1, 'DS-12', 'Dust seal', 6.00),
       (1, 'GR-01', 'Grease', 5.00),
       (3, 'HO-08', 'Hose', 24.90),
       (3, 'SC-20', 'Starter cord', 9.50),
       (1, 'SP-07', 'Spark plug', 6.50),
       (1, 'SR-02', 'Seal ring', 2.50),
       (2, 'TB-14', 'Trimmer blade', 14.75),
       (3, 'CH-07', 'Drill chuck', 35.00);

INSERT INTO part_fit (part_id, product_id)
VALUES (1, 2), (1, 10), (2, 2), (3, 2), (3, 10), (3, 15),
       (4, 2), (4, 5), (4, 6), (5, 3), (5, 15),
       (6, 5), (6, 6), (6, 16), (7, 5), (7, 6), (7, 16),
       (8, 3), (8, 4), (8, 15), (9, 14), (10, 1), (10, 7);

INSERT INTO part_used (maintenance_id, part_id, quantity, unit_price)
VALUES (2, 2, 1, 36.50), (2, 3, 2, 6.00),
       (3, 6, 1, 9.50), (3, 7, 1, 6.50),
       (4, 4, 1, 5.00),
       (6, 1, 2, 17.00), (6, 2, 1, 38.00),
       (7, 9, 1, 14.75),
       (9, 5, 1, 24.90), (9, 8, 2, 2.50),
       (10, 4, 1, 5.00);

UPDATE maintenance AS m
SET technician_id = w.technician_id, hours = w.hours
FROM (VALUES (1, 6, 0.50), (2, 8, 2.50), (3, 6, 1.75), (4, 6, 0.50),
             (5, 8, 1.00), (6, 8, 3.50), (7, 6, 0.50), (8, 8, 1.00),
             (9, 6, 0.75), (10, 6, 0.50))
     AS w (maintenance_id, technician_id, hours)
WHERE m.maintenance_id = w.maintenance_id;

COMMIT;

\set QUIET off
\unset ON_ERROR_STOP
\echo 'Done. The database harbor has 4 more tables for the workshop.'
