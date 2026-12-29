# SQL: The Standard and PostgreSQL

The scripts and data files for the book *SQL: The Standard and PostgreSQL* by Vlad Ponoran. They build Harbor Rentals, the invented company that hires out tools in all the chapters.

You need PostgreSQL 19 and its client `psql`. Chapter 2 of the book shows how to install both on Windows, macOS and Linux.

## Getting the files

Choose **Code** and then **Download ZIP** on this page, and unpack the file. Or clone the repository with Git. Keep all the files together in one folder, because the examples in the book expect them next to each other.

## Creating the database

Open a Command Prompt or terminal window, use `cd` to go to the folder that holds these files, and run:

```bash
psql -U postgres -f create-database.sql
psql -U postgres -d harbor -f harbor.sql
```

The first line creates the empty database `harbor`. You need it only once. The second line creates the tables and fills them:

```text
Loading Harbor Rentals...
Done. The database harbor has 11 tables.
```

Then connect, from the same folder:

```bash
psql -U postgres -d harbor
```

## Starting again

Run `harbor.sql` whenever you want the original data back. Inside `psql`:

```text
\i harbor.sql
```

**Warning:** the script first removes everything in the schema `public` of the database `harbor`, including tables that you have made there yourself. Keep your own work in another database.

## The files

`harbor.sql` is enough for most of the book. The chapters tell you when to run one of the others. Run `harbor.sql` first each time.

| File | Chapters | What it does |
| --- | --- | --- |
| `create-database.sql` | 2 | Creates the empty database `harbor` |
| `harbor.sql` | From 2 on | Creates the 11 tables, or brings the original data back |
| `delivery.sql` | 12, 23 | Adds the vans, the tours and the deliveries |
| `workshop.sql` | 13, 14, 15, 27 | Adds the suppliers and the parts of the workshop |
| `staff.sql` | 16, 23 | Creates the roles and their permissions |
| `drop-staff.sql` | 16 | Removes these roles from the server |
| `kits-and-roads.sql` | 18, 22 | Adds the kits of tools and the roads between the towns |
| `functions.sql` | 23, 24, 25 | Creates the functions and the procedure of chapter 23 |
| `big-harbor.sql` | 24 to 27 | Adds 36 shops and ten years of rentals. Needs about 500 MB |
| `coast-files.sql` | 26 | Writes five CSV files, about 110 MB, into the current folder. Run `big-harbor.sql` before it |
| `guides.sql` | 27 | Adds the guides for the website |
| `reviews.sql` | 27 | Adds 200,000 reviews. Run `big-harbor.sql` before it |

These files are data. You load them with `\copy`, as the chapters show:

| File | Chapters | What is in it |
| --- | --- | --- |
| `july-prices.csv` | 11, 13, 21 | New prices for July |
| `july-errors.csv` | 11, 12 | The same prices, with a mistake on purpose |
| `workshop.csv` | 13 | Tom Baker's list of jobs and parts |
| `orders.jsonl` | 20 | Two orders, one JSON document on each line |
| `shop-places.csv` | 27 | Latitude and longitude of the 40 shops |

Chapter 1 needs no database. If you want to try its queries all the same, run `ch01-setup.sql` in an empty database of its own, not in `harbor`. It creates the small product table of that chapter.

**Roles belong to the whole server.** `staff.sql` and `drop-staff.sql` remove the roles with the names of chapter 16, such as `lucy_chen`, `staff` and `website`. If your server has roles of its own with these names, use another server.

## Solutions

The solutions to all the exercises are in Appendix B of the book.

## License

The files in this repository are under the MIT License. See [LICENSE](LICENSE). The text of the book is not part of this repository, and the license does not cover it.

All people, companies and places in the data are invented.

Postgres, PostgreSQL and the Slonik Logo are trademarks or registered trademarks of the PostgreSQL Community Association of Canada, and used with their permission.
