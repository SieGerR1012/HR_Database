--1. Необходимо нормализовать исходную таблицу.
--2. Получившиеся отношения должны быть не ниже 3 Нормальной Формы.
--3. В результате должна быть диаграмма из не менее чем 5 нормализованных отношений и 1 таблицы с историчностью, соответствующей требованиям SCD4.
--4. Контролировать целостность данных в таблице с историчными данными необходимо с помощью триггерной функции.

-----
-- Создаём схему
CREATE SCHEMA IF NOT EXISTS job;
SET search_path TO job;

-- Создание таблиц

-- Город
CREATE TABLE city (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) UNIQUE
);

-- Адрес
CREATE TABLE address (
    id SERIAL NOT NULL PRIMARY KEY,
    city_id INT NOT NULL REFERENCES city(id),
    street VARCHAR(100) NOT NULL,
    UNIQUE (city_id, street)
);

-- Персона
CREATE TABLE person (
    ID SERIAL PRIMARY KEY,
    first_name VARCHAR(50),
    last_name VARCHAR(50),
    birth_date DATE,
    email VARCHAR(100) UNIQUE,
    address_id INT REFERENCES address(id)
);

-- Департамент
CREATE TABLE department (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100),
    address_id INT REFERENCES address(id)
);

-- Должность
CREATE TABLE position (
    id SERIAL PRIMARY KEY,
    department_id INT REFERENCES department(id),
    title VARCHAR(100),
    UNIQUE (department_id, title)
);

-- Сотрудник
CREATE TABLE employee (
    id SERIAL NOT NULL  PRIMARY KEY,
    person_id INT NOT NULL  REFERENCES person(id),
    position_id INT NOT NULL  REFERENCES position(id),
    start_date DATE NOT NULL,
    end_date DATE NULL,
    manager_id INT NULL REFERENCES person(id),
    salary MONEY NOT NULL,
    salary_changed_at DATE,
    UNIQUE (person_id, position_id, start_date)
);

-- История трудоустройства (SCD4)
CREATE TABLE employee_salary_history (
    id SERIAL PRIMARY KEY,
    employee_id INT NOT NULL,
    salary MONEY NOT NULL,
    salary_changed_at DATE,
    changed_at TIMESTAMPTZ NOT NULL
);

---------------------------------------------------------------
CREATE OR REPLACE FUNCTION log_employee_salary_change()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'UPDATE' AND OLD.salary IS DISTINCT FROM NEW.salary THEN
        INSERT INTO employee_salary_history (
            employee_id, salary, salary_changed_at, changed_at
        ) VALUES (
            OLD.id, OLD.salary, OLD.salary_changed_at,CURRENT_TIMESTAMP
        );

        RETURN NEW;

    ELSIF TG_OP = 'DELETE' THEN
        INSERT INTO employee_salary_history (
            employee_id, salary, salary_changed_at, changed_at
        ) VALUES (
            OLD.id, OLD.salary, OLD.salary_changed_at,CURRENT_TIMESTAMP
        );

        RETURN OLD;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;


-- Триггер
CREATE TRIGGER trg_employee_salary_change
BEFORE UPDATE OR DELETE ON employee
FOR EACH ROW
EXECUTE FUNCTION log_employee_salary_change();
----------------------------------------------------------------------------------
-- Горда
INSERT INTO city (name) VALUES
    ('Bradford'),
    ('Birmingham'),
    ('Swansea');

-- Улицы
INSERT INTO address (city_id, street)
SELECT id, street FROM city, (VALUES
    ('72 Shaw Land Lake Holly GL1'),
    ('113 Meadow Freyaview W1D'),
    ('40 Wood Isle Port BS4')
) AS v(street)
WHERE name = 'Bradford';

-- Для Birmingham
INSERT INTO address (city_id, street)
SELECT id, street FROM city, (VALUES
    ('8 Row West Tonytown BT60'),
    ('91 Davies Points New LU7'),
    ('625 Bailey Center RM12'),
    ('63 Knight Corn East HU14')
) AS v(street)
WHERE name = 'Birmingham';

-- Для Swansea
INSERT INTO address (city_id, street)
SELECT id, 'Studio 12 Way Lake M46'
FROM city
WHERE name = 'Swansea';


-- Сотрудники
INSERT INTO person (first_name, last_name, birth_date, email, address_id)
VALUES
('Mary', 'Roberts', '1975-07-15', 'MaryRoberts@default.com',
    (SELECT id FROM address WHERE street = '72 Shaw Land Lake Holly GL1')),
('Oscar', 'Fowler', '1988-11-01', 'OscarFowler@default.com',
    (SELECT id FROM address WHERE street = '8 Row West Tonytown BT60')),
('Everett', 'Garcia', '1981-05-22', 'EverettGarcia@default.com',
    (SELECT id FROM address WHERE street = '91 Davies Points New LU7')),
('John', 'Obrien', '1978-03-31', 'JohnObrien@default.com',
    (SELECT id FROM address WHERE street = 'Studio 12 Way Lake M46')),
('Linda', 'Smith', '1989-07-07', 'LindaSmith@default.com',
    (SELECT id FROM address WHERE street = '63 Knight Corn East HU14')),
('Leon', 'Mitchell', '1982-04-10', 'LeonMitchell@default.com',				-- Руководители
    (SELECT id FROM address WHERE street = '113 Meadow Freyaview W1D')),
('Sharon', 'Hunter', '1985-09-25', 'SharonHunter@default.com',
    (SELECT id FROM address WHERE street = '113 Meadow Freyaview W1D')),
('David', 'Morgan', '1990-02-13', 'DavidMorgan@default.com',
    (SELECT id FROM address WHERE street = '625 Bailey Center RM12')),
('William', 'Lewis', '1983-11-17', 'WilliamLewis@default.com',
    (SELECT id FROM address WHERE street = '625 Bailey Center RM12')),
('Charles', 'Johnson', '1979-06-05', 'CharlesJohnson@default.com',
    (SELECT id FROM address WHERE street = '557 Harbours New Sally BR6'));

-- Департаменты
INSERT INTO department (name, address_id)
VALUES
('Design', (SELECT id FROM address WHERE street = '113 Meadow Freyaview W1D')),
('Maintenance and Administration', (SELECT id FROM address WHERE street = '113 Meadow Freyaview W1D')),
('IT Help Desk', (SELECT id FROM address WHERE street = '625 Bailey Center RM12')),
('Project Office', (SELECT id FROM address WHERE street = '625 Bailey Center RM12')),
('Software Development', (SELECT id FROM address WHERE street = '557 Harbours New Sally BR6'));

-- Должности
INSERT INTO position (department_id, title)
VALUES
((SELECT id FROM department WHERE name = 'Design'), 'Graphic Designer'),
((SELECT id FROM department WHERE name = 'Maintenance and Administration'), 'Web Designer'),
((SELECT id FROM department WHERE name = 'IT Help Desk'), 'Computer Programmer'),
((SELECT id FROM department WHERE name = 'Project Office'), 'Project Manager'),
((SELECT id FROM department WHERE name = 'Maintenance and Administration'), 'Project Office Team Leader'),
((SELECT id FROM department WHERE name = 'Software Development'), 'Web Application Developer'),
((SELECT id FROM department WHERE name = 'Software Development'), 'Analyst');


-- Mary Roberts
INSERT INTO employee (person_id, position_id, start_date, end_date, manager_id, salary, salary_changed_at)
VALUES
(
  (SELECT id FROM person WHERE email = 'MaryRoberts@default.com'),
  (SELECT p.id FROM position p JOIN department d ON p.department_id = d.id WHERE p.title = 'Graphic Designer' AND d.name = 'Design'),
  '2017-08-20', '2019-01-31',
  (SELECT id FROM person WHERE email = 'LeonMitchell@default.com'),
  17000,
  '2017-08-20'
),
(
  (SELECT id FROM person WHERE email = 'MaryRoberts@default.com'),
  (SELECT p.id FROM position p JOIN department d ON p.department_id = d.id WHERE p.title = 'Graphic Designer' AND d.name = 'Design'),
  '2019-02-21', '2020-12-31',
  (SELECT id FROM person WHERE email = 'SharonHunter@default.com'),
  18500,
  '2019-02-21'
),
(
  (SELECT id FROM person WHERE email = 'MaryRoberts@default.com'),
  (SELECT p.id FROM position p JOIN department d ON p.department_id = d.id WHERE p.title = 'Web Designer' AND d.name = 'Maintenance and Administration'),
  '2021-01-01', NULL,
  (SELECT id FROM person WHERE email = 'EverettGarcia@default.com'),
  23500,
  '2021-01-01'
);

-- Oscar Fowler
INSERT INTO employee (person_id, position_id, start_date, end_date, manager_id, salary, salary_changed_at)
VALUES (
  (SELECT id FROM person WHERE email = 'OscarFowler@default.com'),
  (SELECT p.id FROM position p JOIN department d ON p.department_id = d.id WHERE p.title = 'Computer Programmer' AND d.name = 'IT Help Desk'),
  '2018-04-11', '2020-03-27',
  (SELECT id FROM person WHERE email = 'EverettGarcia@default.com'),
  19700,
  '2018-04-11'
);

-- Everett Garcia
INSERT INTO employee (person_id, position_id, start_date, end_date, manager_id, salary, salary_changed_at)
VALUES
(
  (SELECT id FROM person WHERE email = 'EverettGarcia@default.com'),
  (SELECT p.id FROM position p JOIN department d ON p.department_id = d.id WHERE p.title = 'Project Manager' AND d.name = 'Project Office'),
  '2015-06-30', '2018-12-17',
  (SELECT id FROM person WHERE email = 'DavidMorgan@default.com'),
  12000,
  '2015-06-30'
),
(
  (SELECT id FROM person WHERE email = 'EverettGarcia@default.com'),
  (SELECT p.id FROM position p JOIN department d ON p.department_id = d.id WHERE p.title = 'Project Office Team Leader' AND d.name = 'Maintenance and Administration'),
  '2018-12-18', NULL,
  (SELECT id FROM person WHERE email = 'WilliamLewis@default.com'),
  27990,
  '2018-12-18'
);

-- John Obrien
INSERT INTO employee (person_id, position_id, start_date, end_date, manager_id, salary, salary_changed_at)
VALUES (
  (SELECT id FROM person WHERE email = 'JohnObrien@default.com'),
  (SELECT p.id FROM position p JOIN department d ON p.department_id = d.id WHERE p.title = 'Web Application Developer' AND d.name = 'Software Development'),
  '2021-05-31', NULL,
  (SELECT id FROM person WHERE email = 'CharlesJohnson@default.com'),
  20100,
  '2021-05-31'
);

-- Linda Smith
INSERT INTO employee (person_id, position_id, start_date, end_date, manager_id, salary, salary_changed_at)
VALUES
(
  (SELECT id FROM person WHERE email = 'LindaSmith@default.com'),
  (SELECT p.id FROM position p JOIN department d ON p.department_id = d.id WHERE p.title = 'Project Manager' AND d.name = 'Project Office'),
  '2016-09-03', '2018-11-12',
  (SELECT id FROM person WHERE email = 'EverettGarcia@default.com'),
  14600,
  '2016-09-03'
),
(
  (SELECT id FROM person WHERE email = 'LindaSmith@default.com'),
  (SELECT p.id FROM position p JOIN department d ON p.department_id = d.id WHERE p.title = 'Analyst' AND d.name = 'Software Development'),
  '2018-11-13', '2020-12-25',
  (SELECT id FROM person WHERE email = 'SharonHunter@default.com'),
  15900,
  '2018-11-13'
);


----------------------------------------------------------------------------------
 -- Изменение зарплаты сотрудника
UPDATE employee
SET
    salary = 85500,
    salary_changed_at = '2023-08-08'
WHERE
    person_id = (SELECT id FROM person WHERE email = 'MaryRoberts@default.com')
    AND end_date IS NULL;


-- Узнать предыдущую зарплату сотрудника
SELECT salary, changed_at
FROM employee_salary_history
WHERE employee_id = 3;

-- Узнать актуальную зарплату сотрудника
SELECT e.salary, salary_changed_at
FROM employee e
WHERE e.id = 3;


SELECT id FROM department WHERE name = 'Software Development';

INSERT INTO position (department_id, title)
VALUES (
    (SELECT id FROM department WHERE name = 'Software Development'),
    'C# Developer'
);

INSERT INTO person (first_name, last_name, birth_date, email, address_id)
VALUES (
    'Alan', 'Norton', '1991-09-14', 'AlanNorton@default.com',
    (SELECT id FROM address WHERE street = '5 Code Lane SA1')
);

INSERT INTO employee (person_id, position_id, start_date, salary, salary_changed_at)
VALUES (
    (SELECT id FROM person WHERE email = 'AlanNorton@default.com'),
    (SELECT id FROM position WHERE title = 'C# Developer'),
    '2021-03-15',
    24500,
    '2021-03-15'
);

UPDATE employee
SET
    salary = 27500,
    salary_changed_at = '2023-11-01'
WHERE person_id = (
    SELECT id FROM person WHERE email = 'AlanNorton@default.com'
)
AND end_date IS NULL;


-- Удаление
DELETE FROM employee
WHERE id = 9;
