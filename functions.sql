-- The functions and the procedure from the first half of chapter 23.
--
-- Run harbor.sql first, and then this script. In psql:
--
--   \i harbor.sql
--   \i functions.sql
--
-- To get rid of the functions again, run harbor.sql.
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
         WHERE table_schema = 'public' AND table_name = 'rental')
   AND NOT EXISTS (
         SELECT * FROM information_schema.routines
         WHERE routine_schema = 'public'
           AND routine_name IN
               ('today', 'rental_price', 'price_of', 'free_days',
                'free_line', 'open_amount', 'split_payment',
                'take_back'))
       AS is_ready \gset
\if :is_ready
\else
  \echo 'Nothing was changed: run harbor.sql first, and then this script.'
  \quit
\endif

\set ON_ERROR_STOP on
\set QUIET on

START TRANSACTION;

-- In a real shop, this would be CURRENT_DATE.
CREATE FUNCTION today() RETURNS date
STABLE
RETURN DATE '2026-06-30';

CREATE FUNCTION rental_price(
  rate numeric, first_day date, due_day date,
  back_day date DEFAULT NULL
)
RETURNS numeric
IMMUTABLE
RETURN rate * (GREATEST(due_day, back_day) - first_day);

CREATE FUNCTION price_of(the_rental rental)
RETURNS numeric
STABLE
RETURN rental_price(
  the_rental.daily_rate, the_rental.start_date,
  the_rental.end_date,
  COALESCE(the_rental.returned_on, today()));

-- The days on which a tool is neither rented out nor in the workshop.
-- A tool that is late is out at least until the end of today.
CREATE FUNCTION free_days(
  the_item integer, first_day date, last_day date
)
RETURNS datemultirange
STABLE
RETURN datemultirange(daterange(first_day, last_day, '[]'))
  - COALESCE(
      (SELECT range_agg(bu.days)
       FROM (SELECT daterange(r.start_date,
                      COALESCE(r.returned_on,
                        GREATEST(r.end_date, today() + 1)))
             FROM rental AS r
             WHERE r.item_id = the_item
             UNION ALL
             SELECT daterange(m.started_on, m.finished_on, '[]')
             FROM maintenance AS m
             WHERE m.item_id = the_item) AS bu (days)),
      datemultirange());

CREATE FUNCTION free_line(
  the_item integer, first_day date, last_day date
)
RETURNS text
STABLE
RETURN (
  SELECT p.name || ' ' || i.serial_number || ': '
         || COALESCE(string_agg(
              to_char(lower(f.piece), 'FMDD FMMon') || ' to '
              || to_char(upper(f.piece) - 1, 'FMDD FMMon'),
              ', ' ORDER BY f.piece), 'not free')
  FROM item AS i
  JOIN product AS p ON p.product_id = i.product_id
  LEFT JOIN unnest(free_days(the_item, first_day, last_day))
    AS f (piece) ON TRUE
  WHERE i.item_id = the_item
  GROUP BY p.name, i.serial_number
);

CREATE FUNCTION open_amount(the_rental integer)
RETURNS numeric
STABLE
LANGUAGE plpgsql
AS $$
DECLARE
  this_rental rental;
  paid numeric;
BEGIN
  SELECT * INTO this_rental
  FROM rental AS r
  WHERE r.rental_id = the_rental;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'There is no rental %.', the_rental;
  END IF;

  SELECT COALESCE(SUM(pay.amount), 0) INTO paid
  FROM payment AS pay
  WHERE pay.rental_id = the_rental;

  RETURN price_of(this_rental) - paid;
END;
$$;

-- Divides an amount among the open rentals of a customer, the oldest
-- first. It only calculates, and writes nothing.
CREATE FUNCTION split_payment(
  the_customer integer, the_amount numeric
)
RETURNS TABLE (for_rental integer, part numeric)
STABLE
LANGUAGE plpgsql
AS $$
DECLARE
  rest numeric := the_amount;
  debt record;
BEGIN
  FOR debt IN
    SELECT r.rental_id, open_amount(r.rental_id) AS amount
    FROM rental AS r
    WHERE r.customer_id = the_customer
    ORDER BY r.start_date, r.rental_id
  LOOP
    CONTINUE WHEN debt.amount <= 0;
    EXIT WHEN rest <= 0;
    for_rental := debt.rental_id;
    part := LEAST(debt.amount, rest);
    rest := rest - part;
    RETURN NEXT;
  END LOOP;

  IF rest > 0 THEN
    RAISE NOTICE 'Too much: % is left.', rest;
  END IF;
END;
$$;

CREATE PROCEDURE take_back(
  the_rental integer,
  the_amount numeric,
  the_method varchar,
  is_broken boolean,
  OUT still_open numeric
)
LANGUAGE plpgsql
AS $$
DECLARE
  the_item integer;
BEGIN
  UPDATE rental AS r
  SET returned_on = today()
  WHERE r.rental_id = the_rental AND r.returned_on IS NULL
  RETURNING r.item_id INTO the_item;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Rental % is not out.', the_rental
      USING HINT = 'Look at the number on the slip again.';
  END IF;

  IF the_amount <> 0 THEN
    INSERT INTO payment
      (rental_id, paid_on, amount, payment_method)
    VALUES (the_rental, today(), the_amount, the_method);
  END IF;

  IF is_broken THEN
    UPDATE item AS i SET item_condition = 'broken'
    WHERE i.item_id = the_item;

    INSERT INTO maintenance (item_id, kind, started_on)
    VALUES (the_item, 'repair', today());
  END IF;

  still_open := open_amount(the_rental);
END;
$$;

COMMIT;

\set QUIET off
\unset ON_ERROR_STOP
\echo 'Done. The functions of chapter 23 are ready.'
