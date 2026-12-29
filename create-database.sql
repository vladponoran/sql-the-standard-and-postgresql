-- Creates the empty database harbor. Run it once, connected to the
-- database postgres:
--
--   psql -U postgres -d postgres -f create-database.sql
--
-- The options give the same sort order on every operating system.

CREATE DATABASE harbor
    TEMPLATE template0
    ENCODING 'UTF8'
    LOCALE_PROVIDER builtin
    BUILTIN_LOCALE 'C.UTF-8'
    LOCALE 'C';
