-- The roles, permissions and policies of chapter 16.
--
-- Run harbor.sql first, and then this script. In psql:
--
--   \i harbor.sql
--   \i staff.sql
--
-- You can run the two again at any time. This script first removes the
-- roles with the names in the list below, and everything that belongs to
-- them in this database. If you have a role of your own with one of these
-- names, do not run it. To get rid of the roles, run harbor.sql and
-- drop-staff.sql.
--
-- If one of the roles owns something in another database, the script stops
-- with an error. Then type ROLLBACK, and start psql again.
--
-- The roles have no passwords. Set one with \password lucy_chen.
-- In the data, today is 30 June 2026.

SELECT current_database() = 'harbor' AS in_harbor \gset
\if :in_harbor
\else
  \echo 'Nothing was changed: this script only runs in a database named harbor.'
  \quit
\endif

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

SELECT EXISTS (
         SELECT * FROM information_schema.tables
         WHERE table_schema = 'public' AND table_name = 'employee')
   AND NOT EXISTS (
         SELECT * FROM information_schema.columns
         WHERE table_schema = 'public' AND table_name = 'employee'
           AND column_name = 'login_name')
       AS is_ready \gset
\if :is_ready
\else
  \echo 'Nothing was changed: run harbor.sql first, and then this script.'
  \quit
\endif

\set ON_ERROR_STOP on
\set QUIET on

START TRANSACTION;
SET LOCAL client_min_messages = warning;

---------------------------------------------------------------------
-- Remove the old roles
---------------------------------------------------------------------

CREATE TEMPORARY TABLE chapter_role ON COMMIT DROP AS
SELECT r.rolname
FROM pg_roles AS r
WHERE NOT r.rolsuper
  AND r.rolname IN
      ('helen_marsh', 'omar_farouk', 'ingrid_solberg', 'peter_novak',
       'lucy_chen', 'ana_costa', 'grace_obi', 'tom_baker',
       'marek_zielinski', 'sam_reed', 'accountant', 'website',
       'staff', 'agent', 'technician', 'manager', 'north_quay',
       'harbor_admin');

SELECT format('DROP OWNED BY %I CASCADE', rolname) FROM chapter_role \gexec
SELECT format('DROP ROLE %I', rolname) FROM chapter_role \gexec

-- What every new database allows to everybody.
GRANT CONNECT, TEMPORARY ON DATABASE harbor TO PUBLIC;

---------------------------------------------------------------------
-- Groups, one for each job
---------------------------------------------------------------------

CREATE ROLE staff;
CREATE ROLE agent;
CREATE ROLE technician;
CREATE ROLE manager;

GRANT staff TO agent, technician;
GRANT agent, technician TO manager;

---------------------------------------------------------------------
-- People and programs
---------------------------------------------------------------------

CREATE ROLE helen_marsh LOGIN;
CREATE ROLE omar_farouk LOGIN;
CREATE ROLE ingrid_solberg LOGIN;
CREATE ROLE peter_novak LOGIN;
CREATE ROLE lucy_chen LOGIN;
CREATE ROLE ana_costa LOGIN;
CREATE ROLE grace_obi LOGIN;
CREATE ROLE tom_baker LOGIN;
CREATE ROLE marek_zielinski LOGIN;
CREATE ROLE sam_reed LOGIN;
CREATE ROLE accountant LOGIN;
CREATE ROLE website LOGIN;

GRANT manager TO helen_marsh, omar_farouk, ingrid_solberg, peter_novak;
GRANT agent TO lucy_chen, ana_costa, grace_obi;
GRANT technician TO tom_baker, marek_zielinski;
GRANT staff TO sam_reed;

-- Omar's second hat: he has to put it on with SET ROLE harbor_admin.
CREATE ROLE harbor_admin BYPASSRLS;
GRANT harbor_admin TO omar_farouk WITH INHERIT FALSE;

-- The name with which each person connects.
ALTER TABLE employee ADD COLUMN login_name varchar(63) UNIQUE;
UPDATE employee SET login_name = LOWER(replace(name, ' ', '_'));

---------------------------------------------------------------------
-- Permissions
---------------------------------------------------------------------

REVOKE CONNECT ON DATABASE harbor FROM PUBLIC;
GRANT CONNECT ON DATABASE harbor TO staff, accountant, website;

GRANT SELECT ON branch TO PUBLIC;

GRANT SELECT ON category, product, price_history, item, customer,
                rental, maintenance
TO staff;
-- Everything except the salary.
GRANT SELECT (employee_id, branch_id, manager_id, name, job_title,
              hired_on, login_name)
ON employee TO staff;

GRANT INSERT, UPDATE ON customer, rental TO agent;
GRANT SELECT, INSERT ON payment TO agent;

GRANT INSERT, UPDATE ON maintenance TO technician;
GRANT UPDATE (item_condition) ON item TO technician, agent;

GRANT INSERT, UPDATE ON product, price_history, item TO manager;

GRANT SELECT ON employee TO helen_marsh, accountant;
GRANT SELECT ON payment, rental, maintenance TO accountant;

GRANT SELECT ON category, product TO website;
GRANT SELECT (item_id, product_id, branch_id, item_condition)
ON item TO website;
GRANT SELECT (customer_id, name, email) ON customer TO website;
-- Without employee_id: nobody at the counter has made this booking.
GRANT SELECT, INSERT (customer_id, item_id, start_date, end_date,
                      daily_rate)
ON rental TO website;
GRANT INSERT ON event_log TO website;

---------------------------------------------------------------------
-- Rules for rows
---------------------------------------------------------------------

-- Everybody sees all the tools, and changes those of their own branch.
ALTER TABLE item ENABLE ROW LEVEL SECURITY;

CREATE POLICY item_read ON item
FOR SELECT
USING (TRUE);

CREATE POLICY item_own_branch ON item
TO staff
USING (branch_id = (SELECT e.branch_id
                    FROM employee AS e
                    WHERE e.login_name = CURRENT_USER));

-- Visitors of the website see only their own rentals.
ALTER TABLE rental ENABLE ROW LEVEL SECURITY;

CREATE POLICY rental_staff ON rental
TO staff
USING (TRUE);

CREATE POLICY rental_accountant ON rental
FOR SELECT TO accountant
USING (TRUE);

CREATE POLICY rental_visitor ON rental
TO website
USING (customer_id =
       CAST(NULLIF(current_setting('harbor.customer', TRUE), '')
            AS integer));

-- When is a tool taken? On purpose without security_invoker, so that the
-- website sees the days of all rentals, but not the customers.
CREATE VIEW taken AS
SELECT item_id, start_date, end_date
FROM rental
WHERE returned_on IS NULL;

GRANT SELECT ON taken TO website;

---------------------------------------------------------------------
-- Helen's office
---------------------------------------------------------------------

GRANT REFERENCES (employee_id) ON employee TO helen_marsh;

CREATE SCHEMA office AUTHORIZATION helen_marsh;
GRANT USAGE ON SCHEMA office TO accountant;
ALTER DEFAULT PRIVILEGES FOR ROLE helen_marsh IN SCHEMA office
GRANT SELECT ON TABLES TO accountant;

---------------------------------------------------------------------
-- Last, because it is for all the tables and views above
---------------------------------------------------------------------

GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO harbor_admin;
-- But not the salaries.
REVOKE ALL PRIVILEGES ON employee FROM harbor_admin;
GRANT SELECT (employee_id, branch_id, manager_id, name, job_title,
              hired_on, login_name)
ON employee TO harbor_admin;

COMMIT;

\set QUIET off
\unset ON_ERROR_STOP
\echo 'Done. The roles of chapter 16 are ready.'
