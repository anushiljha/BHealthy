-- The phone's food file, format 1. SQLite keeps these rules in the file itself, so the same
-- ones hold when it's checked. What they can't say is in phone.py.
--
-- Items have numbers to keep the pairs small. The numbers change when the item table grows,
-- so anything kept outside this file goes by an item's name.

CREATE TABLE about (
    only_row INTEGER PRIMARY KEY CHECK (only_row = 1),
    meals    INTEGER NOT NULL CHECK (meals > 0) -- how many real meals were counted
) STRICT;

CREATE TABLE item (
    id      INTEGER PRIMARY KEY,
    name    TEXT    NOT NULL UNIQUE CHECK (name <> ''),
    shelf   TEXT    NOT NULL CHECK (shelf <> ''),
    role    TEXT    CHECK (role IN ('protein', 'vegetable', 'base', 'flavor')), -- null for the rest, such as onion
    assumed INTEGER NOT NULL CHECK (assumed IN (0, 1)), -- 1 when it's always at home
    meals   INTEGER NOT NULL CHECK (meals >= 0) -- how many use it
) STRICT;

-- Every name an item goes by, its own included, in lowercase singular words.
CREATE TABLE item_name (
    name TEXT    PRIMARY KEY CHECK (name <> ''),
    item INTEGER NOT NULL REFERENCES item
) STRICT, WITHOUT ROWID;

-- How many meals use both items. Two items with no row are never cooked together.
CREATE TABLE pair (
    first  INTEGER NOT NULL REFERENCES item,
    second INTEGER NOT NULL REFERENCES item,
    meals  INTEGER NOT NULL CHECK (meals > 0),
    PRIMARY KEY (first, second),
    CHECK (first < second)
) STRICT, WITHOUT ROWID;

-- One serving of a food, and what USDA says is in 100 g of it.
CREATE TABLE serving (
    kind       TEXT    NOT NULL CHECK (kind IN ('protein', 'base', 'extra')),
    item       INTEGER NOT NULL REFERENCES item,
    grams      INTEGER NOT NULL CHECK (grams > 0),
    grams_each INTEGER NOT NULL CHECK (grams_each >= 0), -- 0 when it's weighed, not counted
    name       TEXT    NOT NULL CHECK (name <> ''), -- in a title: "eggs"
    phrase     TEXT    NOT NULL, -- a base's place in a title: "over rice"
    amount     TEXT    NOT NULL, -- "{grams} g dry rice"
    prepare    TEXT    NOT NULL, -- what a protein needs before the style's steps
    done       TEXT    NOT NULL, -- and how to tell that it's done
    usda       TEXT    NOT NULL CHECK (usda <> ''),
    protein    REAL    NOT NULL CHECK (protein BETWEEN 0 AND 100),
    calories   REAL    NOT NULL CHECK (calories BETWEEN 0 AND 902), -- pure fat has 902
    PRIMARY KEY (kind, item)
) STRICT, WITHOUT ROWID;

-- Words in {braces} are filled in when an idea is put together.
CREATE TABLE style (
    id          INTEGER PRIMARY KEY,
    name        TEXT    NOT NULL UNIQUE CHECK (name <> ''),
    title       TEXT    NOT NULL CHECK (title <> ''),
    how         TEXT    NOT NULL CHECK (how <> ''),
    oil         INTEGER NOT NULL CHECK (oil IN (0, 1)), -- 1 when a spoon of oil is counted
    title_alone TEXT    NOT NULL, -- when what the style adds is the only protein
    how_alone   TEXT    NOT NULL
) STRICT;

-- What a style can't do without: one item of each need, the lowest swap first.
CREATE TABLE style_need (
    style INTEGER NOT NULL REFERENCES style,
    need  INTEGER NOT NULL CHECK (need > 0),
    swap  INTEGER NOT NULL CHECK (swap > 0),
    item  INTEGER NOT NULL REFERENCES item,
    PRIMARY KEY (style, need, swap)
) STRICT, WITHOUT ROWID;

CREATE TABLE style_nice (
    style INTEGER NOT NULL REFERENCES style,
    place INTEGER NOT NULL CHECK (place > 0),
    item  INTEGER NOT NULL REFERENCES item,
    PRIMARY KEY (style, place)
) STRICT, WITHOUT ROWID;

CREATE TABLE style_base (
    style INTEGER NOT NULL REFERENCES style,
    place INTEGER NOT NULL CHECK (place > 0),
    item  INTEGER NOT NULL REFERENCES item,
    PRIMARY KEY (style, place)
) STRICT, WITHOUT ROWID;

-- A protein the style brings along, such as the egg in fried rice.
CREATE TABLE style_adds (
    style INTEGER NOT NULL REFERENCES style,
    item  INTEGER NOT NULL REFERENCES item,
    grams INTEGER NOT NULL CHECK (grams > 0),
    PRIMARY KEY (style, item)
) STRICT, WITHOUT ROWID;

-- The proteins that suit a style. One with no row here isn't suggested.
CREATE TABLE style_protein (
    style   INTEGER NOT NULL REFERENCES style,
    item    INTEGER NOT NULL REFERENCES item,
    meals   INTEGER NOT NULL CHECK (meals > 0), -- the real ones behind it
    minutes INTEGER NOT NULL CHECK (minutes >= 0), -- the middle of theirs, or 0 when none say
    PRIMARY KEY (style, item)
) STRICT, WITHOUT ROWID;
