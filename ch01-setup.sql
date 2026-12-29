-- The simplified product table used in chapter 1. Run it in an empty database.
CREATE TABLE product (
    product_id  integer PRIMARY KEY,
    name        varchar(40) NOT NULL,
    daily_rate  numeric(8,2) NOT NULL
);

INSERT INTO product (product_id, name, daily_rate)
VALUES (1, 'Cordless drill',  12.00),
       (2, 'Floor sander',    38.00),
       (3, 'Pressure washer', 29.50),
       (4, 'Tile cutter',     24.00),
       (5, 'Concrete mixer',  45.00);
