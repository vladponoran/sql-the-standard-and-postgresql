-- What 200,000 customers have written, for chapter 27 of the book.
--
-- Run harbor.sql and big-harbor.sql first, and then this script:
--
--   \i harbor.sql
--   \i big-harbor.sql
--   \i reviews.sql
--
-- It makes one table, review, and needs about 35 MB on the disk. To get
-- rid of it again, run harbor.sql.
--
-- The texts are put together from parts, and which part comes where is
-- calculated from the number of the rental. So everybody gets the same
-- reviews.

SELECT current_database() = 'harbor' AS in_harbor \gset
\if :in_harbor
\else
  \echo 'Nothing was changed: this script only runs in a database named harbor.'
  \quit
\endif

SELECT COUNT(*) FILTER (WHERE table_name IN ('rental', 'item')) = 2
   AND COUNT(*) FILTER (WHERE table_name = 'review') = 0 AS is_ready
FROM information_schema.tables
WHERE table_schema = 'public' \gset
\if :is_ready
SELECT (SELECT COUNT(*) FROM rental) = 1000000 AS is_ready \gset
\endif
\if :is_ready
\else
  \echo 'Nothing was changed: run harbor.sql and big-harbor.sql first,'
  \echo 'and then this script.'
  \quit
\endif

\set ON_ERROR_STOP on
\set QUIET on
\echo 'Writing 200000 reviews. Please wait...'

START TRANSACTION;

-- A number from 0 to size - 1 that looks like chance, but is always the
-- same for the same n and the same purpose.
CREATE FUNCTION pg_temp.pick(n bigint, purpose integer, size integer)
RETURNS integer
IMMUTABLE
RETURN CAST((hashint8extended(n, purpose) & 9007199254740991) % size
            AS integer);

-- "text number n of this list", for the purpose given
CREATE FUNCTION pg_temp.one_of(n bigint, purpose integer, list text[])
RETURNS text
IMMUTABLE
RETURN list[1 + (hashint8extended(n, purpose) & 9007199254740991)
                % CARDINALITY(list)];

CREATE TABLE review (
    review_id   integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    rental_id   integer NOT NULL UNIQUE,
    written_on  date NOT NULL,
    stars       integer NOT NULL CHECK (stars BETWEEN 1 AND 5),
    body        text NOT NULL
);

INSERT INTO review (rental_id, written_on, stars, body)
SELECT v.rental_id, v.returned_on + pg_temp.pick(v.rental_id, 61, 6),
       CASE v.mood WHEN 0 THEN 1 + pg_temp.pick(v.rental_id, 62, 2)
                   WHEN 1 THEN 3
                   ELSE 4 + pg_temp.pick(v.rental_id, 62, 2) END,
       concat_ws(' ',
         -- what it was for
         format(pg_temp.one_of(v.rental_id, 63, ARRAY[
           'We rented the %s for %s.',
           'I needed the %s for %s.',
           'My neighbor told me about this shop, so I took the %s for %s.',
           'The %s was for %s.',
           'I had never used a tool like the %s before. It was for %s.',
           'This was my second time with the %s, now for %s.']),
           LOWER(v.product),
           pg_temp.one_of(v.rental_id, 64, ARRAY[
             'a terrace behind the house', 'the garden of my parents',
             'our new kitchen', 'the old barn', 'a tree house',
             'the bathroom', 'a wall between two rooms',
             'the stairs in the hall', 'a school project',
             'my daughter''s first flat', 'the boat', 'the garage',
             'a stage at the summer party', 'the chicken house',
             'the front door', 'a long fence', 'the roof of the shed',
             'our cafe', 'a bed for my son', 'the club house'])),
         -- how it was
         CASE v.mood
           WHEN 0 THEN pg_temp.one_of(v.rental_id, 65, ARRAY[
             'It was dirty when I got it.',
             'A screw was missing.',
             'Nobody in the shop could explain it to me.',
             'I waited half an hour at the counter.']
             || CASE v.power WHEN 'battery' THEN ARRAY[
                  'The battery was empty after ten minutes.',
                  'One of the batteries did not charge at all.',
                  'The case was broken.']
                WHEN 'mains' THEN ARRAY[
                  'The cable was too short for our garden.',
                  'It stopped twice, and I had to come back to the shop.']
                WHEN 'petrol' THEN ARRAY[
                  'It did not start on the second day.',
                  'It was so loud that my neighbors complained.'] END
             || CASE WHEN v.has_blade THEN ARRAY[
                  'The blade was blunt, and nobody had told me.'] END)
           WHEN 1 THEN pg_temp.one_of(v.rental_id, 65, ARRAY[
             'It was fine, but heavier than I had thought.',
             'It did its job, no more and no less.',
             'It is not new any more, but it works.',
             'It took me an hour to understand how it works.',
             'The price is fine, but the shop closes too early.']
             || CASE WHEN v.power = 'battery' THEN ARRAY[
                  'The battery could be stronger.'] END)
           ELSE pg_temp.one_of(v.rental_id, 65, ARRAY[
             'It was clean, and it did everything that I wanted.',
             'It was in good order.',
             'The people in the shop showed me everything.',
             'It saved me two days of work.',
             'Everything was ready when I came.',
             'I finished before lunch.',
             'Even my father was impressed.']
             || CASE WHEN v.power = 'battery' THEN ARRAY[
                  'The battery lasted the whole day.',
                  'It was light and quiet.'] END
             || CASE WHEN v.has_blade THEN ARRAY[
                  'The blade was sharp and left a clean edge.',
                  'It was strong enough for the old wood.'] END) END,
         -- the rare ones
         CASE WHEN pg_temp.pick(v.rental_id, 66, 6000) = 0
                   AND v.power IS NOT NULL
              THEN pg_temp.one_of(v.rental_id, 67, ARRAY[
                'Then there was smoke, and I switched it off.',
                'After an hour it smelled of burning, and I stopped.',
                'It started to smoke while I was working.',
                'The motor was so hot that I burned my finger.'])
              WHEN pg_temp.pick(v.rental_id, 66, 6000) BETWEEN 1 AND 4
              THEN 'It smelled of cigarettes. Please ask people not to smoke near your tools.'
              WHEN pg_temp.pick(v.rental_id, 66, 6000) BETWEEN 5 AND 9
                   AND v.has_blade
              THEN 'I cut my hand, because the guard over the blade was loose.'
              WHEN pg_temp.pick(v.rental_id, 66, 6000) BETWEEN 10 AND 200
                   AND v.power = 'battery'
              THEN 'The batery has to be better next time.' END,
         -- the end
         pg_temp.one_of(v.rental_id, 68, ARRAY[
           NULL, NULL,
           CASE WHEN v.mood = 0 THEN 'Never again.'
                ELSE 'Thank you!' END,
           CASE WHEN v.mood = 0 THEN 'I would like my money back.'
                ELSE 'I will come back.' END,
           CASE WHEN v.mood = 0 THEN 'What a pity.'
                ELSE 'I can recommend it.' END,
           'Parking in front of the shop is difficult.',
           'You can bring it back until six.',
           'I booked it on the website.']))
FROM (
  SELECT r.rental_id, r.returned_on, p.name AS product,
         p.specs ->> 'power' AS power,
         p.name IN ('Circular saw', 'Jigsaw', 'Tile cutter',
                    'Hedge trimmer') AS has_blade,
         CASE WHEN pg_temp.pick(r.rental_id, 60, 10) = 0 THEN 0
              WHEN pg_temp.pick(r.rental_id, 60, 10) < 3 THEN 1
              ELSE 2 END AS mood
  FROM rental AS r
  JOIN item AS i ON i.item_id = r.item_id
  JOIN product AS p ON p.product_id = i.product_id
  WHERE r.returned_on < DATE '2026-06-24'
    AND r.rental_id > 48
    AND pg_temp.pick(r.rental_id, 59, 4) = 0
  ORDER BY r.rental_id DESC
  FETCH FIRST 200000 ROWS ONLY
) AS v
ORDER BY v.rental_id;

ALTER TABLE review
  ADD CONSTRAINT review_rental_id_fkey
    FOREIGN KEY (rental_id) REFERENCES rental;

COMMIT;

DROP FUNCTION pg_temp.pick;
DROP FUNCTION pg_temp.one_of;

VACUUM (ANALYZE) review;

\set QUIET off
\unset ON_ERROR_STOP
\echo 'Done. The table review has 200000 texts.'
