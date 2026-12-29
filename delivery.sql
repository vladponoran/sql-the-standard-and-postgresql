-- The delivery tables of chapter 12, in the database harbor.
--
-- Run harbor.sql first, and then this script. In psql:
--
--   \i harbor.sql
--   \i delivery.sql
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
         WHERE table_schema = 'public' AND table_name = 'customer')
   AND NOT EXISTS (
         SELECT * FROM information_schema.columns
         WHERE table_schema = 'public'
           AND (table_name IN ('van', 'delivery_fee', 'tour', 'delivery')
                OR (table_name = 'customer' AND column_name = 'street')))
       AS is_ready \gset
\if :is_ready
\else
  \echo 'Nothing was changed: run harbor.sql first, and then this script.'
  \quit
\endif

\set ON_ERROR_STOP on
\set QUIET on

START TRANSACTION;

ALTER TABLE customer ADD COLUMN street varchar(80);

UPDATE customer AS c
SET street = s.street
FROM (VALUES (2, '8 Dock Street'), (4, '3 Mill Lane'),
             (6, '14 Chapel Lane'), (7, '2 Promenade'),
             (10, '1 School Hill'))
     AS s (customer_id, street)
WHERE c.customer_id = s.customer_id;

CREATE TABLE van (
    van_id      integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    plate       varchar(10) NOT NULL UNIQUE,
    payload_kg  integer NOT NULL CHECK (payload_kg > 0),
    tail_lift   boolean NOT NULL DEFAULT FALSE,
    bought_on   date NOT NULL DEFAULT CURRENT_DATE,
    sold_on     date,
    CONSTRAINT van_sold_check CHECK (sold_on >= bought_on)
);

-- city is empty for "everywhere else". There is only one such row.
CREATE TABLE delivery_fee (
    delivery_fee_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    city        varchar(40) UNIQUE NULLS NOT DISTINCT,
    fee         numeric(6,2) NOT NULL CHECK (fee >= 0)
);

-- One van makes one tour a day, and nobody drives two vans on one day.
CREATE TABLE tour (
    van_id      integer NOT NULL REFERENCES van,
    tour_date   date NOT NULL,
    driver_id   integer NOT NULL REFERENCES employee (employee_id),
    PRIMARY KEY (van_id, tour_date),
    UNIQUE (driver_id, tour_date)
);

-- van_id, tour_date and stop_no are empty until the delivery has a tour.
CREATE TABLE delivery (
    delivery_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    rental_id   integer NOT NULL REFERENCES rental ON DELETE CASCADE,
    task        varchar(10) NOT NULL
                CHECK (task IN ('bring', 'collect')),
    van_id      integer,
    tour_date   date,
    stop_no     integer CHECK (stop_no > 0),
    fee         numeric(6,2) NOT NULL CHECK (fee >= 0),
    UNIQUE (rental_id, task),
    CONSTRAINT delivery_stop_key
        UNIQUE (van_id, tour_date, stop_no) DEFERRABLE,
    CONSTRAINT delivery_planned_check
        CHECK (van_id IS NULL OR stop_no IS NOT NULL),
    CONSTRAINT delivery_tour_fkey
        FOREIGN KEY (van_id, tour_date) REFERENCES tour
        MATCH FULL
        ON UPDATE CASCADE
        ON DELETE SET NULL
);

INSERT INTO van (plate, payload_kg, tail_lift, bought_on)
VALUES ('PE 204 K', 900, FALSE, DATE '2026-06-22'),
       ('PE 377 B', 1250, TRUE, DATE '2026-06-29');

INSERT INTO delivery_fee (city, fee)
VALUES ('Port Ellery', 10.00), ('Ashcombe', 15.00),
       ('Westbrook', 20.00), (NULL, 30.00);

INSERT INTO tour (van_id, tour_date, driver_id)
VALUES (1, DATE '2026-07-02', 10),
       (2, DATE '2026-07-06', 8);

INSERT INTO delivery (rental_id, task, van_id, tour_date, stop_no, fee)
VALUES (44, 'collect', 1, DATE '2026-07-02', 1, 10.00),
       (41, 'collect', 1, DATE '2026-07-02', 2, 15.00),
       (42, 'collect', 2, DATE '2026-07-06', 1, 10.00),
       (47, 'bring', 2, DATE '2026-07-06', 2, 15.00),
       (43, 'collect', NULL, NULL, NULL, 20.00),
       (48, 'bring', NULL, NULL, NULL, 10.00);

COMMIT;

\set QUIET off
\unset ON_ERROR_STOP
\echo 'Done. The database harbor has 4 more tables for the vans.'
