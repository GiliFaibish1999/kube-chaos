

-- =========================
-- Drop & Create Database
-- =========================
DROP DATABASE IF EXISTS spells_db;
CREATE DATABASE spells_db
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE spells_db;

-- =========================
-- Create spells table
-- =========================
CREATE TABLE spells (
    spell_id INT(11) NOT NULL AUTO_INCREMENT,
    spell VARCHAR(40) NOT NULL,
    spell_usage VARCHAR(100),
    color ENUM('Blue', 'Red', 'Green', 'Yellow') NOT NULL,
    is_evil BOOLEAN NOT NULL DEFAULT FALSE,
    difficulty INT NOT NULL,
    PRIMARY KEY (spell_id),
    CHECK (difficulty BETWEEN 1 AND 5)
);

-- =========================
-- Insert spell data
-- =========================
INSERT INTO spells (spell, spell_usage, color, is_evil, difficulty) VALUES
('Accio', 'Summoning charm', 'Blue', FALSE, 4),
('Glisseo', 'Turns a staircase into a slide', 'Green', FALSE, 1),
('Impervius', 'Protects caster from a variety of substances, including water and fire', 'Blue', FALSE, 4),
('Wingardium Leviosa/Locomotor', 'Levitates objects', 'Red', FALSE, 2),
('Scourgify', 'Cleans things', 'Yellow', FALSE, 1),
('Portus', 'Creates a portkey', 'Red', FALSE, 1),
('Orchideous', 'Grows flowers from end of wand', 'Red', FALSE, 1),
('Lumos', 'Makes wand emit light', 'Yellow', FALSE, 1),
('Reparo', 'Repairs broken objects', 'Red', FALSE, 2),


-- =========================
-- create user
-- =========================
CREATE USER IF NOT EXISTS 'spells_user'@'%' IDENTIFIED WITH mysql_native_password BY 'spellspass';
GRANT ALL PRIVILEGES ON *.* TO 'spells_user'@'%' WITH GRANT OPTION;
FLUSH PRIVILEGES;