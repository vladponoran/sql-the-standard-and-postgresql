-- Removes the roles of chapter 16 from the server, with everything that
-- belongs to them in the database harbor.
--
--   \i harbor.sql
--   \i drop-staff.sql
--
-- Roles do not belong to one database, so harbor.sql alone does not
-- remove them. This script touches only the roles in the list below. If
-- you have a role of your own with one of these names, do not run it.
--
-- If one of the roles owns something in another database, the script stops
-- with an error. Then type ROLLBACK, and start psql again.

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

\set ON_ERROR_STOP on
\set QUIET on

START TRANSACTION;
SET LOCAL client_min_messages = warning;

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

COMMIT;

\set QUIET off
\unset ON_ERROR_STOP
\echo 'Done. The roles of chapter 16 are gone.'
