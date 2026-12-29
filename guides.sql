-- The guides of Tom Baker for the website of Harbor Rentals, for
-- chapter 27 of the book.
--
-- Run harbor.sql first, and then this script. In psql:
--
--   \i harbor.sql
--   \i guides.sql
--
-- It makes one table, guide, with 24 short texts: 22 in English and 2 in
-- Spanish. To get rid of it again, run harbor.sql.

SELECT current_database() = 'harbor' AS in_harbor \gset
\if :in_harbor
\else
  \echo 'Nothing was changed: this script only runs in a database named harbor.'
  \quit
\endif

SELECT COUNT(*) FILTER (WHERE table_name = 'product') = 1
   AND COUNT(*) FILTER (WHERE table_name = 'guide') = 0 AS is_ready
FROM information_schema.tables
WHERE table_schema = 'public' \gset
\if :is_ready
\else
  \echo 'Nothing was changed: run harbor.sql first, and then this script.'
  \quit
\endif

\set ON_ERROR_STOP on
\set QUIET on

START TRANSACTION;

-- product_id is empty for a guide that is not about one product.
CREATE TABLE guide (
    guide_id    integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product_id  integer REFERENCES product,
    lang        varchar(2) NOT NULL CHECK (lang IN ('en', 'es')),
    title       varchar(60) NOT NULL UNIQUE,
    body        text NOT NULL
);

INSERT INTO guide (product_id, lang, title, body)
VALUES
    (1, 'en', 'Drilling without a cable', 'A cordless drill makes holes in wood, plastic and metal. Choose a slow speed for metal and a fast one for wood. Let the tool do the work, and do not push. Charge both batteries before you begin, because an empty battery always comes at the wrong moment.'),
    (7, 'en', 'Holes in brick and concrete', 'An ordinary drill only scratches concrete. A hammer drill hits the wall while it turns. Look for cables and pipes in the wall first. Put a piece of tape on the drill bit to see the depth, and wear glasses, because small pieces of stone fly far.'),
    (8, 'en', 'Which one for which cut?', 'A circular saw cuts long, straight lines in boards and panels. A jigsaw is slower, but it can follow a curve. If you want to put a sink into a worktop, you need both. Let the saw reach its full speed before it touches the wood, and keep the cable behind you.'),
    (9, 'en', 'Cutting curves', 'Draw the line on the wood with a pencil. Clamp the board to the table, so that both hands are free. A fine blade leaves a clean edge, and a coarse one is faster. For thin metal, take a special blade and a little oil. Always switch the jigsaw off before you lay it down.'),
    (2, 'en', 'An old floor like new', 'Sanding a wooden floor takes three rounds, with coarse, medium and fine paper. Move along the boards, never across them. Keep the drum moving, or it leaves a hollow in the floor. Empty the dust bag outside after each round, because fine wood dust can catch fire.'),
    (10, 'en', 'Doors and furniture', 'Take the door off and lay it on two supports. The orbital sander removes old paint without deep scratches. Begin with coarse paper and end with a fine one. Paint from before 1980 may contain lead. Then do not sand it, and ask us first.'),
    (5, 'en', 'Mixing concrete', 'Put half of the water into the drum first, then the gravel, the sand and the cement, and then the rest of the water. Mix for three minutes. Good concrete is wet, but it does not run. Clean the drum at once, because tomorrow it will be stone. The mixer has a petrol engine, so never use it in a closed room.'),
    (6, 'en', 'A trench for a pipe', 'Before you dig, ask the town where the gas pipes and the cables are. The trench digger works backward, so begin at the house. After rain, wait a day, because wet ground falls back into the trench. Children and dogs must stay away.'),
    (4, 'en', 'Tiles without broken corners', 'Fill the tank of the tile cutter with clean water. The water cools the blade and holds the dust. Push the tile slowly and evenly. For a hole in the middle of a tile, you need a drill with a diamond bit. Try the first cut on a broken tile.'),
    (3, 'en', 'Cleaning stone with high pressure', 'The pressure washer removes moss and dirt from stone and brick. Keep the lance half a meter away from the wall, and never point it at people, animals or windows. Do not use it on soft wood. Wash a car with low pressure and from a distance.'),
    (11, 'en', 'Safe on a ladder', 'Put the ladder on firm ground, one meter away from the wall for every four meters of height. Somebody should hold it. Wear shoes, not sandals. Do not lean to the side. Climb down and move the ladder. In strong wind, stay on the ground.'),
    (12, 'en', 'Building the tower', 'You need two people and half an hour for the scaffold tower. Lock the brakes on all four wheels before anybody climbs up. Close the platform behind you. Never move the tower while somebody is on it. If you work on a street, ask the town for permission.'),
    (13, 'en', 'Leaves in autumn', 'Wait until the leaves are dry, because wet ones stick to the ground. Blow with the wind and not against it. One battery is enough for about 40 minutes. In most towns, leaf blowers are only allowed on working days.'),
    (14, 'en', 'A straight hedge', 'Stretch a string at the height that you want. Cut the sides first, from below, and then the top. Between March and July, birds have their nests in the hedge, so only cut what has grown this year. Keep both hands on the hedge trimmer until the blade has stopped.'),
    (15, 'en', 'Stains in the carpet', 'Vacuum the carpet before you wash it. Try the soap in a corner first. Red wine comes out best while it is fresh, with cold water. Work in lines from the window to the door, and open the windows. A carpet needs a day to dry.'),
    (16, 'en', 'Making the ground firm', 'The plate compactor makes sand and gravel firm before you lay stones. Work in layers of ten centimeters. Water the sand a little, so that there is less dust. The machine weighs 88 kilograms, so bring a second person for the car.'),
    (NULL, 'en', 'A garden shed in three days', 'On the first day, make the ground firm and flat. On the second day, do the sawing and build the walls on the grass. On the third day, put up the walls, screw the roof on, and paint the wood. You need a saw, a drill, a ladder and two friends.'),
    (NULL, 'en', 'A terrace behind the house', 'Dig 30 centimeters deep and fill the hole with gravel and sand. Make every layer firm. Lay the stones from the house to the garden, with a small slope, so that rain runs away. Stones at the edge must be cut, so rent the tile cutter for the last day only.'),
    (NULL, 'en', 'How renting works', 'You can book a tool in the shop or on this website. Bring your card and something with your name on it. We show you how the tool works. Bring it back clean, before the shop closes. If you need it longer, call us, because somebody else may be waiting for it.'),
    (NULL, 'en', 'After an accident', 'Switch the tool off and pull the plug, or take out the battery. Help the person first and call the emergency number. Then call the shop. Do not repair the tool, and do not use it again. Write down what you saw and at what time, while you still remember it.'),
    (NULL, 'en', 'Noise and neighbors', 'A concrete mixer or a saw can be heard three houses away. In our towns, loud work is allowed on weekdays from eight to six, and on Saturdays until one. Tell your neighbors before you start. A piece of cake helps more than a letter afterwards.'),
    (NULL, 'en', 'Batteries in winter', 'Cold batteries are empty sooner. Keep them in the house, and carry the second one in your jacket. Never charge a battery that is frozen. If a battery is hot or has changed its form, put it outside and call us.'),
    (9, 'es', 'Cortar madera con la sierra de calar', 'La sierra de calar corta curvas en madera y metal. Marque la curva antes de empezar. Las sierras necesitan una hoja fina para metal y una hoja gruesa para madera. Mantenga los dedos lejos de la hoja, y apague la sierra antes de dejarla en la mesa.'),
    (11, 'es', 'La escalera sin peligro', 'Ponga la escalera sobre un suelo firme. Una persona sube y otra persona sujeta la escalera. Lleve zapatos y no sandalias. No trabaje en la escalera con viento fuerte.');

COMMIT;

ANALYZE guide;

\set QUIET off
\unset ON_ERROR_STOP
\echo 'Done. The table guide has 24 texts.'
