-- The kits and the roads of chapter 18, in the database harbor.
--
-- Run harbor.sql first, and then this script. In psql:
--
--   \i harbor.sql
--   \i kits-and-roads.sql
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
         WHERE table_schema = 'public' AND table_name = 'product')
   AND NOT EXISTS (
         SELECT * FROM information_schema.tables
         WHERE table_schema = 'public'
           AND table_name IN ('kit', 'kit_content', 'road', 'way'))
       AS is_ready \gset
\if :is_ready
\else
  \echo 'Nothing was changed: run harbor.sql first, and then this script.'
  \quit
\endif

\set ON_ERROR_STOP on
\set QUIET on

START TRANSACTION;

CREATE TABLE kit (
    kit_id      integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name        varchar(40) NOT NULL UNIQUE
);

-- A line contains either a product or another kit, never both.
CREATE TABLE kit_content (
    kit_id      integer NOT NULL REFERENCES kit,
    product_id  integer REFERENCES product,
    inner_kit_id integer REFERENCES kit,
    quantity    integer NOT NULL CHECK (quantity > 0),
    UNIQUE (kit_id, product_id),
    UNIQUE (kit_id, inner_kit_id),
    CHECK ((product_id IS NULL) <> (inner_kit_id IS NULL)),
    CHECK (inner_kit_id <> kit_id)
);

-- A road can be used in both directions, but it is stored only once.
CREATE TABLE road (
    town_a      varchar(40) NOT NULL,
    town_b      varchar(40) NOT NULL,
    km          integer NOT NULL CHECK (km > 0),
    PRIMARY KEY (town_a, town_b),
    CHECK (town_a < town_b)
);

INSERT INTO kit (name)
VALUES ('Drill set'), ('Tiling set'), ('Wood set'), ('Crew kit'),
       ('Site kit');

INSERT INTO kit_content (kit_id, product_id, inner_kit_id, quantity)
VALUES (1, 7, NULL, 1), (1, 1, NULL, 1),
       (2, 4, NULL, 1), (2, NULL, 1, 1),
       (3, 8, NULL, 1), (3, 9, NULL, 1), (3, 10, NULL, 2),
       (3, NULL, 1, 1),
       (4, NULL, 2, 1), (4, NULL, 3, 1), (4, 11, NULL, 1),
       (5, NULL, 4, 2), (5, 12, NULL, 1), (5, 5, NULL, 1);

INSERT INTO road (town_a, town_b, km)
VALUES ('Ashcombe', 'Fernhill', 8),
       ('Ashcombe', 'Port Ellery', 24),
       ('Ashcombe', 'Westbrook', 15),
       ('Fernhill', 'Port Ellery', 14),
       ('Fernhill', 'Westbrook', 27),
       ('Gull Point', 'Seal Bay', 5),
       ('Port Ellery', 'Saltmarsh', 9),
       ('Saltmarsh', 'Westbrook', 36);

-- One row is one direction of a road.
CREATE VIEW way (from_town, to_town, km) AS
SELECT town_a, town_b, km FROM road
UNION ALL
SELECT town_b, town_a, km FROM road;

COMMIT;

\set QUIET off
\unset ON_ERROR_STOP
\echo 'Done. The database harbor has 3 more tables and a view.'
