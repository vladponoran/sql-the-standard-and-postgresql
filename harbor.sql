-- Harbor Rentals, the sample database of the book
-- "SQL: The Standard and PostgreSQL". Needs PostgreSQL 19 and psql.
--
--   psql -U postgres -d harbor -f harbor.sql
--
-- Run it again whenever you want the original data back.
-- WARNING: it first removes everything in the schema "public" of the
-- database harbor, including objects you created there yourself.
--
-- All people, companies and places are invented.
-- In the data, today is 30 June 2026.

SELECT current_database() = 'harbor' AS in_harbor \gset
\if :in_harbor
\else
  \echo 'Nothing was changed: this script only runs in a database named harbor.'
  \quit
\endif

-- If you still play another role (chapter 16), go back to your own.
\set QUIET on
SET ROLE NONE;
\set QUIET off
SELECT rolsuper AS is_super FROM pg_roles WHERE rolname = CURRENT_USER \gset
\if :is_super
\else
  \echo 'Nothing was changed: connect as the user postgres first, with'
  \echo '  \\c harbor postgres'
  \quit
\endif

\set ON_ERROR_STOP on
\set QUIET on
\echo 'Loading Harbor Rentals...'

START TRANSACTION;
SET LOCAL client_min_messages = warning;

-- Settings for every new connection to this database, so that your
-- results look like the ones in the book.
ALTER DATABASE harbor SET timezone = 'UTC';
ALTER DATABASE harbor SET datestyle = 'ISO, MDY';
ALTER DATABASE harbor SET lc_messages = 'C';
-- big-harbor.sql (chapter 24) switches these two off.
ALTER DATABASE harbor RESET max_parallel_workers_per_gather;
ALTER DATABASE harbor RESET max_parallel_maintenance_workers;

DROP SCHEMA IF EXISTS public CASCADE;
CREATE SCHEMA public AUTHORIZATION pg_database_owner;
GRANT USAGE ON SCHEMA public TO PUBLIC;
COMMENT ON SCHEMA public IS 'standard public schema';
SET LOCAL search_path = public;

---------------------------------------------------------------------
-- Tables
---------------------------------------------------------------------

CREATE TABLE branch (
    branch_id   integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name        varchar(40) NOT NULL UNIQUE,
    city        varchar(40) NOT NULL,
    phone       varchar(20),
    opened_on   date NOT NULL
);

-- manager_id is empty for the head of the company.
CREATE TABLE employee (
    employee_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    branch_id   integer NOT NULL REFERENCES branch,
    manager_id  integer REFERENCES employee,
    name        varchar(60) NOT NULL,
    job_title   varchar(40) NOT NULL,
    hired_on    date NOT NULL,
    salary      numeric(8,2) NOT NULL CHECK (salary > 0)
);

CREATE TABLE customer (
    customer_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    kind        varchar(10) NOT NULL
                CHECK (kind IN ('person', 'company')),
    name        varchar(60) NOT NULL,
    email       varchar(100) UNIQUE,
    phone       varchar(20),
    city        varchar(40),
    registered_on date NOT NULL
);

-- parent_id is empty for a top-level category.
CREATE TABLE category (
    category_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    parent_id   integer REFERENCES category,
    name        varchar(40) NOT NULL UNIQUE
);

-- A product is a model. daily_rate is the current price of one day.
CREATE TABLE product (
    product_id  integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    category_id integer NOT NULL REFERENCES category,
    name        varchar(40) NOT NULL UNIQUE,
    daily_rate  numeric(8,2) NOT NULL CHECK (daily_rate > 0),
    description text,
    specs       jsonb
);

-- A rate applies from valid_from up to, but not including, valid_to.
-- valid_to is empty for the current rate.
CREATE TABLE price_history (
    product_id  integer NOT NULL REFERENCES product,
    valid_from  date NOT NULL,
    valid_to    date,
    daily_rate  numeric(8,2) NOT NULL CHECK (daily_rate > 0),
    PRIMARY KEY (product_id, valid_from),
    CHECK (valid_to > valid_from)
);

-- An item is one physical tool that can be hired out.
CREATE TABLE item (
    item_id     integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product_id  integer NOT NULL REFERENCES product,
    branch_id   integer NOT NULL REFERENCES branch,
    serial_number varchar(20) NOT NULL UNIQUE,
    item_condition varchar(10) NOT NULL
                CHECK (item_condition IN ('new', 'good', 'worn', 'broken')),
    purchased_on date NOT NULL,
    purchase_price numeric(10,2) NOT NULL
);

-- The customer pays for the days from start_date up to, but not
-- including, end_date, the day the item is due back. returned_on is
-- empty until it comes back. employee_id is empty for online bookings.
CREATE TABLE rental (
    rental_id   integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    customer_id integer NOT NULL REFERENCES customer,
    item_id     integer NOT NULL REFERENCES item,
    employee_id integer REFERENCES employee,
    start_date  date NOT NULL,
    end_date    date NOT NULL,
    returned_on date,
    daily_rate  numeric(8,2) NOT NULL CHECK (daily_rate > 0),
    CHECK (end_date > start_date),
    CHECK (returned_on >= start_date)
);

-- A negative amount is a refund.
CREATE TABLE payment (
    payment_id  integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    rental_id   integer NOT NULL REFERENCES rental,
    paid_on     date NOT NULL,
    amount      numeric(10,2) NOT NULL CHECK (amount <> 0),
    payment_method varchar(10) NOT NULL
                CHECK (payment_method IN ('card', 'cash', 'transfer'))
);

-- finished_on and cost are empty while the work is going on.
CREATE TABLE maintenance (
    maintenance_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    item_id     integer NOT NULL REFERENCES item,
    kind        varchar(10) NOT NULL
                CHECK (kind IN ('inspection', 'repair')),
    started_on  date NOT NULL,
    finished_on date,
    cost        numeric(8,2) CHECK (cost >= 0),
    notes       text,
    CHECK (finished_on >= started_on)
);

-- Events of the website. customer_id is empty for unknown visitors.
CREATE TABLE event_log (
    event_id    bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    happened_at timestamptz NOT NULL,
    event_type  varchar(20) NOT NULL,
    customer_id integer REFERENCES customer,
    details     jsonb
);

---------------------------------------------------------------------
-- Data
---------------------------------------------------------------------

INSERT INTO branch
    (branch_id, name, city, phone, opened_on)
OVERRIDING SYSTEM VALUE
VALUES
    (1, 'Harbor Road', 'Port Ellery', '555-0100', '2012-04-02'),
    (2, 'North Quay', 'Port Ellery', '555-0101', '2016-09-12'),
    (3, 'Mill Road', 'Ashcombe', '555-0102', '2019-03-04'),
    (4, 'Station Yard', 'Westbrook', NULL, '2026-06-01');
ALTER TABLE branch ALTER COLUMN branch_id RESTART WITH 5;

INSERT INTO employee
    (employee_id, branch_id, manager_id, name, job_title, hired_on, salary)
OVERRIDING SYSTEM VALUE
VALUES
    (1, 1, NULL, 'Helen Marsh', 'Managing director', '2012-04-02', 6200.00),
    (2, 1, 1, 'Omar Farouk', 'Branch manager', '2013-02-11', 4300.00),
    (3, 2, 1, 'Ingrid Solberg', 'Branch manager', '2016-09-01', 4300.00),
    (4, 3, 1, 'Peter Novak', 'Branch manager', '2019-03-04', 4100.00),
    (5, 1, 2, 'Lucy Chen', 'Rental agent', '2018-06-18', 2900.00),
    (6, 1, 2, 'Tom Baker', 'Technician', '2015-10-05', 3300.00),
    (7, 2, 3, 'Ana Costa', 'Rental agent', '2021-05-10', 2800.00),
    (8, 2, 3, 'Marek Zielinski', 'Technician', '2022-01-17', 3000.00),
    (9, 3, 4, 'Grace Obi', 'Rental agent', '2023-08-21', 2700.00),
    (10, 1, 5, 'Sam Reed', 'Trainee', '2026-02-02', 2100.00);
ALTER TABLE employee ALTER COLUMN employee_id RESTART WITH 11;

INSERT INTO customer
    (customer_id, kind, name, email, phone, city, registered_on)
OVERRIDING SYSTEM VALUE
VALUES
    (1, 'person', 'Alice Moreno', 'alice.moreno@example.com', '555-0111', 'Port Ellery', '2024-02-14'),
    (2, 'company', 'Baxter Builders', 'office@baxter.example', '555-0112', 'Port Ellery', '2023-05-03'),
    (3, 'person', 'Daniel Kim', 'daniel.kim@example.com', NULL, 'Ashcombe', '2024-06-22'),
    (4, 'company', 'Green Acre Gardens', 'hello@greenacre.example', '555-0114', 'Westbrook', '2024-03-08'),
    (5, 'person', 'Nadia Osman', 'Nadia.Osman@Example.com', '555-0115', 'Port Ellery', '2025-01-19'),
    (6, 'person', 'Victor Lang', NULL, '555-0116', 'Ashcombe', '2025-03-30'),
    (7, 'company', 'Tidewater Hotel', 'facilities@tidewater.example', '555-0117', 'Port Ellery', '2023-11-27'),
    (8, 'person', 'Rosa Moreno', 'rosa.moreno@example.com', '555-0118', 'Port Ellery', '2025-04-12'),
    (9, 'person', 'Ben Carter', NULL, NULL, 'Westbrook', '2025-07-05'),
    (10, 'company', 'Oakfield School', 'caretaker@oakfield.example', '555-0120', 'Ashcombe', '2024-09-02'),
    (11, 'person', 'Mia Jensen', 'mia.jensen@example.com', '555-0121', NULL, '2025-10-16'),
    (12, 'company', 'Harbor Lights Cafe', 'owner@harborlights.example', NULL, 'Port Ellery', '2025-12-01'),
    (13, 'person', 'Leo Fischer', 'leo.fischer@example.com', '555-0123', 'Ashcombe', '2026-01-24'),
    (14, 'person', 'Priya Nair', 'priya.nair@example.com', NULL, 'Port Ellery', '2026-05-11'),
    (15, 'company', 'Westbrook Council', 'works@westbrook.example', '555-0125', 'Westbrook', '2026-06-08');
ALTER TABLE customer ALTER COLUMN customer_id RESTART WITH 16;

INSERT INTO category
    (category_id, parent_id, name)
OVERRIDING SYSTEM VALUE
VALUES
    (1, NULL, 'Power tools'),
    (2, 1, 'Drills'),
    (3, 1, 'Saws'),
    (4, 1, 'Sanders'),
    (5, NULL, 'Building'),
    (6, 5, 'Concrete'),
    (7, 5, 'Access'),
    (8, 5, 'Tiling'),
    (9, NULL, 'Garden'),
    (10, 9, 'Digging'),
    (11, NULL, 'Cleaning'),
    (12, 2, 'Hammer drills'),
    (13, NULL, 'Heating');
ALTER TABLE category ALTER COLUMN category_id RESTART WITH 14;

INSERT INTO product
    (product_id, category_id, name, daily_rate, description, specs)
OVERRIDING SYSTEM VALUE
VALUES
    (1, 2, 'Cordless drill', 12.00, 'Light drill for wood and metal, with two batteries.', '{"power": "battery", "volts": 18, "weight_kg": 1.6, "includes": ["charger", "case"]}'),
    (2, 4, 'Floor sander', 38.00, 'Drum sander for wooden floors. Collects its own dust.', '{"power": "mains", "watts": 2200, "weight_kg": 78, "includes": ["dust bag"]}'),
    (3, 11, 'Pressure washer', 29.50, 'Cleans stone, brick and vehicles with cold water.', '{"power": "mains", "watts": 2900, "weight_kg": 23.5, "includes": ["hose", "lance"]}'),
    (4, 8, 'Tile cutter', 24.00, 'Electric wet cutter for floor and wall tiles.', '{"power": "mains", "watts": 800, "weight_kg": 19}'),
    (5, 6, 'Concrete mixer', 45.00, 'Mixes concrete and mortar on site. Tips to empty.', '{"power": "petrol", "liters": 90, "weight_kg": 62}'),
    (6, 10, 'Trench digger', 38.00, 'Digs narrow trenches for pipes and cables.', '{"power": "petrol", "depth_cm": 60, "weight_kg": 95}'),
    (7, 12, 'Hammer drill', 16.00, 'Drills into brick and concrete.', '{"power": "mains", "watts": 1050, "weight_kg": 3.4, "includes": ["case", "drill bits"]}'),
    (8, 3, 'Circular saw', 15.50, 'Straight cuts in boards and wooden panels.', '{"power": "mains", "watts": 1400, "weight_kg": 4.1}'),
    (9, 3, 'Jigsaw', 11.00, 'Curved cuts in wood, plastic and thin metal.', '{"power": "battery", "volts": 18, "weight_kg": 2.3, "includes": ["charger"]}'),
    (10, 4, 'Orbital sander', 13.50, 'Fine sanding of furniture, doors and wooden frames.', '{"power": "mains", "watts": 300, "weight_kg": 1.9}'),
    (11, 7, 'Extension ladder', 14.00, 'Aluminum ladder in two sections.', '{"height_m": 7.5, "weight_kg": 17}'),
    (12, 7, 'Scaffold tower', 34.00, 'Mobile tower with a platform and brakes on the wheels.', '{"height_m": 6.2, "weight_kg": 128}'),
    (13, 9, 'Leaf blower', 13.50, 'Clears leaves from lawns and paths.', '{"power": "battery", "volts": 36, "weight_kg": 2.8, "includes": ["charger"]}'),
    (14, 9, 'Hedge trimmer', 14.00, NULL, '{"power": "battery", "volts": 36, "weight_kg": 3.9}'),
    (15, 11, 'Carpet cleaner', 27.00, 'Washes carpets and sofas with warm water.', '{"power": "mains", "watts": 1250, "weight_kg": 16}'),
    (16, 6, 'Plate compactor', 42.00, NULL, NULL);
ALTER TABLE product ALTER COLUMN product_id RESTART WITH 17;

INSERT INTO price_history
    (product_id, valid_from, valid_to, daily_rate)
VALUES
    (1, '2025-01-01', '2025-09-01', 10.00),
    (1, '2025-09-01', '2026-04-01', 11.00),
    (1, '2026-04-01', NULL, 12.00),
    (2, '2025-01-01', '2026-03-01', 35.00),
    (2, '2026-03-01', NULL, 38.00),
    (3, '2025-01-01', '2025-10-01', 27.00),
    (3, '2025-10-01', '2026-03-01', 31.00),
    (3, '2026-03-01', NULL, 29.50),
    (4, '2025-01-01', NULL, 24.00),
    (5, '2025-01-01', '2026-04-01', 42.00),
    (5, '2026-04-01', NULL, 45.00),
    (6, '2025-01-01', NULL, 38.00),
    (7, '2025-01-01', '2026-01-01', 15.00),
    (7, '2026-01-01', NULL, 16.00),
    (8, '2025-01-01', NULL, 15.50),
    (9, '2025-01-01', NULL, 11.00),
    (10, '2025-01-01', NULL, 13.50),
    (11, '2025-01-01', NULL, 14.00),
    (12, '2025-01-01', '2026-04-01', 32.00),
    (12, '2026-04-01', NULL, 34.00),
    (13, '2025-01-01', NULL, 13.50),
    (14, '2025-01-01', NULL, 14.00),
    (15, '2025-01-01', NULL, 27.00),
    (16, '2026-06-15', NULL, 42.00);

INSERT INTO item
    (item_id, product_id, branch_id, serial_number, item_condition, purchased_on, purchase_price)
OVERRIDING SYSTEM VALUE
VALUES
    (1, 1, 1, 'HR-01-001', 'good', '2023-03-06', 139.00),
    (2, 1, 1, 'HR-01-002', 'worn', '2020-05-11', 125.00),
    (3, 1, 2, 'HR-01-003', 'good', '2024-02-19', 145.00),
    (4, 1, 3, 'HR-01-004', 'new', '2026-03-16', 159.00),
    (5, 2, 1, 'HR-02-001', 'good', '2021-09-13', 1850.00),
    (6, 2, 2, 'HR-02-002', 'worn', '2017-04-24', 1620.00),
    (7, 3, 1, 'HR-03-001', 'good', '2022-06-07', 640.00),
    (8, 3, 3, 'HR-03-002', 'good', '2023-05-15', 660.00),
    (9, 4, 2, 'HR-04-001', 'good', '2020-10-19', 410.00),
    (10, 5, 1, 'HR-05-001', 'worn', '2016-03-21', 980.00),
    (11, 5, 3, 'HR-05-002', 'good', '2022-04-04', 1150.00),
    (12, 6, 2, 'HR-06-001', 'good', '2021-02-08', 2300.00),
    (13, 7, 1, 'HR-07-001', 'good', '2022-11-14', 210.00),
    (14, 7, 3, 'HR-07-002', 'broken', '2019-07-01', 185.00),
    (15, 8, 1, 'HR-08-001', 'good', '2023-01-23', 175.00),
    (16, 8, 2, 'HR-08-002', 'good', '2023-01-23', 175.00),
    (17, 9, 1, 'HR-09-001', 'new', '2025-11-03', 130.00),
    (18, 10, 2, 'HR-10-001', 'good', '2021-06-28', 95.00),
    (19, 11, 1, 'HR-11-001', 'good', '2018-03-12', 260.00),
    (20, 11, 3, 'HR-11-002', 'good', '2019-04-08', 275.00),
    (21, 12, 2, 'HR-12-001', 'good', '2020-08-17', 1980.00),
    (22, 13, 3, 'HR-13-001', 'good', '2024-09-30', 190.00),
    (23, 14, 3, 'HR-14-001', 'worn', '2019-05-20', 205.00),
    (24, 15, 1, 'HR-15-001', 'good', '2022-02-14', 520.00),
    (25, 15, 2, 'HR-15-002', 'new', '2026-01-12', 560.00);
ALTER TABLE item ALTER COLUMN item_id RESTART WITH 26;

INSERT INTO rental
    (rental_id, customer_id, item_id, employee_id, start_date, end_date, returned_on, daily_rate)
OVERRIDING SYSTEM VALUE
VALUES
    (1, 2, 10, 2, '2026-01-05', '2026-01-17', '2026-01-17', 42.00),
    (2, 7, 24, 2, '2026-01-07', '2026-01-10', '2026-01-10', 27.00),
    (3, 1, 1, NULL, '2026-01-09', '2026-01-11', '2026-01-11', 11.00),
    (4, 2, 5, NULL, '2026-01-14', '2026-01-18', '2026-01-18', 35.00),
    (5, 7, 18, 7, '2026-01-18', '2026-01-19', '2026-01-19', 13.50),
    (6, 3, 12, 7, '2026-01-28', '2026-01-29', '2026-01-31', 38.00),
    (7, 9, 11, NULL, '2026-01-29', '2026-01-30', '2026-01-30', 42.00),
    (8, 8, 11, 9, '2026-01-30', '2026-02-06', '2026-02-06', 42.00),
    (9, 1, 12, 7, '2026-01-31', '2026-02-04', '2026-02-04', 38.00),
    (10, 2, 12, 7, '2026-02-07', '2026-02-11', '2026-02-11', 38.00),
    (11, 4, 2, 5, '2026-02-12', '2026-02-14', '2026-02-14', 11.00),
    (12, 10, 21, 7, '2026-02-16', '2026-02-23', '2026-02-23', 32.00),
    (13, 7, 24, NULL, '2026-02-21', '2026-02-24', '2026-02-26', 27.00),
    (14, 11, 25, 3, '2026-02-27', '2026-03-01', '2026-03-01', 27.00),
    (15, 11, 25, 7, '2026-03-07', '2026-03-09', '2026-03-09', 27.00),
    (16, 4, 22, 9, '2026-03-09', '2026-03-19', '2026-03-21', 13.50),
    (17, 11, 24, 5, '2026-03-17', '2026-03-20', '2026-03-20', 27.00),
    (18, 2, 11, 9, '2026-03-23', '2026-04-06', '2026-04-08', 42.00),
    (19, 7, 17, 2, '2026-03-24', '2026-03-28', '2026-03-30', 11.00),
    (20, 2, 24, 5, '2026-03-24', '2026-03-27', '2026-03-27', 27.00),
    (21, 11, 24, 5, '2026-03-29', '2026-03-30', '2026-03-30', 27.00),
    (22, 2, 10, 2, '2026-04-07', '2026-04-21', '2026-04-21', 45.00),
    (23, 2, 22, 4, '2026-04-07', '2026-04-08', '2026-04-08', 13.50),
    (24, 3, 9, 7, '2026-04-10', '2026-04-15', '2026-04-15', 24.00),
    (25, 7, 25, 7, '2026-04-28', '2026-04-30', '2026-04-30', 27.00),
    (26, 3, 9, 7, '2026-05-02', '2026-05-05', '2026-05-04', 24.00),
    (27, 4, 23, 9, '2026-05-07', '2026-05-10', '2026-05-09', 14.00),
    (28, 8, 2, 2, '2026-05-08', '2026-05-09', '2026-05-09', 12.00),
    (29, 1, 24, NULL, '2026-05-08', '2026-05-11', '2026-05-11', 27.00),
    (30, 2, 15, NULL, '2026-05-14', '2026-05-15', '2026-05-15', 15.50),
    (31, 11, 16, NULL, '2026-05-17', '2026-05-20', '2026-05-20', 15.50),
    (32, 8, 22, 9, '2026-05-18', '2026-05-25', '2026-05-24', 13.50),
    (33, 1, 11, 4, '2026-05-19', '2026-05-20', '2026-05-20', 45.00),
    (34, 1, 9, 7, '2026-05-22', '2026-05-23', '2026-05-25', 24.00),
    (35, 1, 4, 4, '2026-05-25', '2026-05-30', '2026-05-30', 12.00),
    (36, 4, 5, 5, '2026-05-28', '2026-05-29', '2026-05-28', 38.00),
    (37, 7, 22, 4, '2026-06-04', '2026-06-05', '2026-06-05', 13.50),
    (38, 6, 3, 7, '2026-06-05', '2026-06-06', '2026-06-06', 12.00),
    (39, 13, 5, 5, '2026-06-06', '2026-06-07', '2026-06-07', 38.00),
    (40, 1, 23, 4, '2026-06-10', '2026-06-13', '2026-06-15', 14.00),
    (41, 6, 6, NULL, '2026-06-12', '2026-06-16', NULL, 38.00),
    (42, 2, 11, NULL, '2026-06-22', '2026-07-06', NULL, 45.00),
    (43, 4, 23, 4, '2026-06-26', '2026-07-03', NULL, 14.00),
    (44, 7, 7, NULL, '2026-06-27', '2026-07-02', NULL, 29.50),
    (45, 14, 18, 3, '2026-06-28', '2026-07-04', NULL, 13.50),
    (46, 5, 1, NULL, '2026-06-29', '2026-07-01', NULL, 12.00),
    (47, 10, 21, NULL, '2026-07-06', '2026-07-16', NULL, 34.00),
    (48, 1, 5, NULL, '2026-07-11', '2026-07-14', NULL, 38.00);
ALTER TABLE rental ALTER COLUMN rental_id RESTART WITH 49;

INSERT INTO payment
    (payment_id, rental_id, paid_on, amount, payment_method)
OVERRIDING SYSTEM VALUE
VALUES
    (1, 1, '2026-01-05', 126.00, 'transfer'),
    (2, 3, '2026-01-09', 22.00, 'cash'),
    (3, 2, '2026-01-13', 81.00, 'transfer'),
    (4, 4, '2026-01-25', 140.00, 'transfer'),
    (5, 1, '2026-01-26', 378.00, 'transfer'),
    (6, 5, '2026-01-26', 13.50, 'transfer'),
    (7, 6, '2026-01-28', 38.00, 'cash'),
    (8, 7, '2026-01-29', 42.00, 'cash'),
    (9, 8, '2026-01-30', 73.50, 'card'),
    (10, 6, '2026-01-31', 76.00, 'cash'),
    (11, 9, '2026-01-31', 152.00, 'card'),
    (12, 8, '2026-02-06', 220.50, 'card'),
    (13, 11, '2026-02-14', 22.00, 'transfer'),
    (14, 12, '2026-02-16', 56.00, 'transfer'),
    (15, 10, '2026-02-18', 152.00, 'transfer'),
    (16, 12, '2026-02-23', 168.00, 'transfer'),
    (17, 13, '2026-02-26', 81.00, 'transfer'),
    (18, 13, '2026-02-26', 54.00, 'transfer'),
    (19, 14, '2026-02-27', 54.00, 'card'),
    (20, 15, '2026-03-07', 54.00, 'cash'),
    (21, 17, '2026-03-17', 81.00, 'card'),
    (22, 18, '2026-03-23', 147.00, 'transfer'),
    (23, 16, '2026-03-28', 135.00, 'transfer'),
    (24, 21, '2026-03-29', 27.00, 'card'),
    (25, 19, '2026-03-30', 22.00, 'transfer'),
    (26, 20, '2026-04-03', 81.00, 'transfer'),
    (27, 19, '2026-04-06', 44.00, 'transfer'),
    (28, 22, '2026-04-07', 157.50, 'transfer'),
    (29, 18, '2026-04-08', 84.00, 'transfer'),
    (30, 24, '2026-04-10', 120.00, 'card'),
    (31, 23, '2026-04-11', 13.50, 'transfer'),
    (32, 18, '2026-04-13', 441.00, 'transfer'),
    (33, 22, '2026-04-21', 472.50, 'transfer'),
    (34, 26, '2026-05-02', 72.00, 'cash'),
    (35, 25, '2026-05-03', 54.00, 'transfer'),
    (36, 26, '2026-05-04', -24.00, 'cash'),
    (37, 28, '2026-05-08', 12.00, 'card'),
    (38, 29, '2026-05-08', 81.00, 'card'),
    (39, 27, '2026-05-12', 42.00, 'transfer'),
    (40, 30, '2026-05-15', 15.50, 'transfer'),
    (41, 31, '2026-05-17', 46.50, 'card'),
    (42, 32, '2026-05-18', 94.50, 'card'),
    (43, 33, '2026-05-19', 45.00, 'card'),
    (44, 34, '2026-05-22', 24.00, 'card'),
    (45, 34, '2026-05-25', 48.00, 'card'),
    (46, 35, '2026-05-25', 60.00, 'cash'),
    (47, 36, '2026-05-31', 38.00, 'transfer'),
    (48, 37, '2026-06-05', 13.50, 'transfer'),
    (49, 38, '2026-06-05', 12.00, 'card'),
    (50, 39, '2026-06-06', 38.00, 'cash'),
    (51, 40, '2026-06-10', 42.00, 'card'),
    (52, 40, '2026-06-15', 28.00, 'card'),
    (53, 44, '2026-06-27', 147.50, 'transfer'),
    (54, 45, '2026-06-28', 81.00, 'card'),
    (55, 46, '2026-06-29', 24.00, 'card'),
    (56, 47, '2026-06-30', 85.00, 'transfer');
ALTER TABLE payment ALTER COLUMN payment_id RESTART WITH 57;

INSERT INTO maintenance
    (maintenance_id, item_id, kind, started_on, finished_on, cost, notes)
OVERRIDING SYSTEM VALUE
VALUES
    (1, 2, 'inspection', '2026-01-12', '2026-01-13', 0.00, NULL),
    (2, 6, 'repair', '2026-01-19', '2026-01-27', 148.50, 'Drum belt replaced'),
    (3, 10, 'repair', '2026-02-09', '2026-02-12', 86.00, 'New starter cord'),
    (4, 5, 'inspection', '2026-03-02', '2026-03-03', 25.00, NULL),
    (5, 12, 'inspection', '2026-03-16', '2026-03-17', 40.00, 'Blade sharpened'),
    (6, 6, 'repair', '2026-04-13', '2026-04-20', 212.00, 'Motor bearings replaced'),
    (7, 23, 'repair', '2026-04-27', '2026-04-30', 34.75, 'Blade replaced'),
    (8, 21, 'inspection', '2026-05-04', '2026-05-05', 40.00, NULL),
    (9, 7, 'repair', '2026-05-18', '2026-05-21', 59.90, 'Leaking hose'),
    (10, 10, 'inspection', '2026-06-01', '2026-06-02', 25.00, NULL),
    (11, 14, 'repair', '2026-06-15', NULL, NULL, 'Waiting for parts'),
    (12, 8, 'inspection', '2026-06-29', NULL, NULL, NULL);
ALTER TABLE maintenance ALTER COLUMN maintenance_id RESTART WITH 13;

INSERT INTO event_log
    (event_id, happened_at, event_type, customer_id, details)
OVERRIDING SYSTEM VALUE
VALUES
    (1, '2026-06-29 08:02:11+00', 'login', 5, '{"device": "phone"}'),
    (2, '2026-06-29 08:02:47+00', 'search', 5, '{"text": "drill", "results": 2}'),
    (3, '2026-06-29 08:03:30+00', 'view', 5, '{"product_id": 1}'),
    (4, '2026-06-29 08:05:02+00', 'booking', 5, '{"product_id": 1, "days": 2}'),
    (5, '2026-06-29 08:41:19+00', 'search', NULL, '{"text": "scaffold", "results": 1}'),
    (6, '2026-06-29 08:41:55+00', 'view', NULL, '{"product_id": 12}'),
    (7, '2026-06-29 09:15:00+00', 'login', 2, '{"device": "desktop"}'),
    (8, '2026-06-29 09:15:48+00', 'search', 2, '{"text": "compactor", "results": 1}'),
    (9, '2026-06-29 09:16:20+00', 'view', 2, '{"product_id": 16}'),
    (10, '2026-06-29 09:16:58+00', 'error', 2, '{"code": 409, "message": "no items available"}'),
    (11, '2026-06-29 10:30:07+00', 'search', NULL, '{"text": "wood chipper", "results": 0}'),
    (12, '2026-06-30 11:02:36+00', 'login', 14, '{"device": "phone"}'),
    (13, '2026-06-30 11:03:12+00', 'view', 14, '{"product_id": 10}'),
    (14, '2026-06-30 11:59:59+00', 'logout', 14, NULL),
    (15, '2026-06-30 13:20:41+00', 'login', 10, '{"device": "desktop"}'),
    (16, '2026-06-30 13:22:05+00', 'booking', 10, '{"product_id": 12, "days": 10}'),
    (17, '2026-06-30 13:22:09+00', 'error', NULL, '{"code": 500, "message": "mail server timeout"}'),
    (18, '2026-06-30 16:45:33+00', 'login', 1, '{"device": "tablet"}'),
    (19, '2026-06-30 16:47:10+00', 'view', 1, '{"product_id": 2}'),
    (20, '2026-06-30 16:49:54+00', 'booking', 1, '{"product_id": 2, "days": 3}');
ALTER TABLE event_log ALTER COLUMN event_id RESTART WITH 21;

COMMIT;

ANALYZE;

\set QUIET off
\unset ON_ERROR_STOP
\echo 'Done. The database harbor has 11 tables.'
