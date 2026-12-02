
PRAGMA foreign_keys = ON;

BEGIN TRANSACTION;

-- 1. Мастера
CREATE TABLE masters (
    id INTEGER PRIMARY KEY,
    last_name TEXT NOT NULL,
    first_name TEXT NOT NULL,
    middle_name TEXT,
    phone TEXT NOT NULL UNIQUE,
    hire_date TEXT NOT NULL DEFAULT (date('now')),
    dismissal_date TEXT,
    salary_percent REAL NOT NULL DEFAULT 30
        CHECK (salary_percent >= 0 AND salary_percent <= 100),
    CHECK (dismissal_date IS NULL OR dismissal_date >= hire_date)
);

-- 2. Индивидуальное расписание мастеров
CREATE TABLE master_schedules (
    id INTEGER PRIMARY KEY,
    master_id INTEGER NOT NULL,
    weekday INTEGER NOT NULL CHECK (weekday BETWEEN 0 AND 6),
    start_time TEXT NOT NULL,
    end_time TEXT NOT NULL,
    FOREIGN KEY (master_id) REFERENCES masters(id)
        ON DELETE RESTRICT,
    UNIQUE (master_id, weekday),
    CHECK (start_time < end_time)
);

-- 3. Справочник услуг
CREATE TABLE services (
    id INTEGER PRIMARY KEY,
    name TEXT NOT NULL UNIQUE,
    description TEXT,
    duration_minutes INTEGER NOT NULL CHECK (duration_minutes > 0),
    price REAL NOT NULL CHECK (price >= 0),
    is_active INTEGER NOT NULL DEFAULT 1
        CHECK (is_active IN (0, 1))
);

-- 4. Предварительная запись
CREATE TABLE appointments (
    id INTEGER PRIMARY KEY,
    client_name TEXT NOT NULL,
    client_phone TEXT NOT NULL,
    master_id INTEGER NOT NULL,
    starts_at TEXT NOT NULL,
    ends_at TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'planned'
        CHECK (status IN ('planned', 'confirmed', 'in_progress',
                          'completed', 'cancelled')),
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (master_id) REFERENCES masters(id)
        ON DELETE RESTRICT,
    CHECK (ends_at > starts_at)
);

-- 5. Услуги, выбранные при записи
CREATE TABLE appointment_services (
    appointment_id INTEGER NOT NULL,
    service_id INTEGER NOT NULL,
    price_at_booking REAL NOT NULL CHECK (price_at_booking >= 0),
    duration_at_booking INTEGER NOT NULL CHECK (duration_at_booking > 0),
    PRIMARY KEY (appointment_id, service_id),
    FOREIGN KEY (appointment_id) REFERENCES appointments(id)
        ON DELETE CASCADE,
    FOREIGN KEY (service_id) REFERENCES services(id)
        ON DELETE RESTRICT
);

-- 6. Заказы на фактически выполненные работы
CREATE TABLE work_orders (
    id INTEGER PRIMARY KEY,
    appointment_id INTEGER NOT NULL UNIQUE,
    completed_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    notes TEXT,
    FOREIGN KEY (appointment_id) REFERENCES appointments(id)
        ON DELETE RESTRICT
);

-- 7. Отдельные выполненные услуги
CREATE TABLE work_order_items (
    id INTEGER PRIMARY KEY,
    work_order_id INTEGER NOT NULL,
    service_id INTEGER NOT NULL,
    master_id INTEGER NOT NULL,
    price REAL NOT NULL CHECK (price >= 0),
    commission_percent REAL NOT NULL
        CHECK (commission_percent >= 0 AND commission_percent <= 100),
    completed_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (work_order_id) REFERENCES work_orders(id)
        ON DELETE RESTRICT,
    FOREIGN KEY (service_id) REFERENCES services(id)
        ON DELETE RESTRICT,
    FOREIGN KEY (master_id) REFERENCES masters(id)
        ON DELETE RESTRICT
);

-- Проверка расписания и занятости мастера при создании записи
CREATE TRIGGER check_appointment_insert
BEFORE INSERT ON appointments
WHEN NEW.status IN ('planned', 'confirmed', 'in_progress')
BEGIN
    SELECT CASE
        WHEN NOT EXISTS (
            SELECT 1
            FROM master_schedules
            WHERE master_id = NEW.master_id
              AND weekday = CAST(strftime('%w', NEW.starts_at) AS INTEGER)
              AND time(NEW.starts_at) >= start_time
              AND time(NEW.ends_at) <= end_time
        )
        THEN RAISE(ABORT, 'Master is not available at this time')
    END;

    SELECT CASE
        WHEN EXISTS (
            SELECT 1
            FROM appointments
            WHERE master_id = NEW.master_id
              AND status IN ('planned', 'confirmed', 'in_progress')
              AND starts_at < NEW.ends_at
              AND ends_at > NEW.starts_at
        )
        THEN RAISE(ABORT, 'Master already has an appointment at this time')
    END;
END;

-- Проверка расписания и занятости при изменении записи
CREATE TRIGGER check_appointment_update
BEFORE UPDATE ON appointments
WHEN NEW.status IN ('planned', 'confirmed', 'in_progress')
BEGIN
    SELECT CASE
        WHEN NOT EXISTS (
            SELECT 1
            FROM master_schedules
            WHERE master_id = NEW.master_id
              AND weekday = CAST(strftime('%w', NEW.starts_at) AS INTEGER)
              AND time(NEW.starts_at) >= start_time
              AND time(NEW.ends_at) <= end_time
        )
        THEN RAISE(ABORT, 'Master is not available at this time')
    END;

    SELECT CASE
        WHEN EXISTS (
            SELECT 1
            FROM appointments
            WHERE master_id = NEW.master_id
              AND id <> NEW.id
              AND status IN ('planned', 'confirmed', 'in_progress')
              AND starts_at < NEW.ends_at
              AND ends_at > NEW.starts_at
        )
        THEN RAISE(ABORT, 'Master already has an appointment at this time')
    END;
END;

-- Индексы для ускорения поиска
CREATE INDEX idx_masters_name
    ON masters(last_name, first_name);

CREATE INDEX idx_masters_dismissal
    ON masters(dismissal_date);

CREATE INDEX idx_appointments_master_date
    ON appointments(master_id, starts_at);

CREATE INDEX idx_appointments_status
    ON appointments(status);

CREATE INDEX idx_work_items_master_date
    ON work_order_items(master_id, completed_at);

CREATE INDEX idx_work_items_service
    ON work_order_items(service_id);

-- Тестовые мастера
INSERT INTO masters
(id, last_name, first_name, middle_name, phone, hire_date, salary_percent)
VALUES
(1, 'Иванов', 'Алексей', 'Сергеевич', '+79001111111', '2023-03-01', 30),
(2, 'Петров', 'Дмитрий', 'Андреевич', '+79002222222', '2024-01-15', 35),
(3, 'Сидоров', 'Николай', 'Игоревич', '+79003333333', '2022-06-10', 40);

-- Расписание: вторник (2), с 09:00 до 18:00
INSERT INTO master_schedules
(master_id, weekday, start_time, end_time)
VALUES
(1, 2, '09:00', '18:00'),
(2, 2, '09:00', '18:00'),
(3, 2, '09:00', '18:00');

-- Тестовые услуги
INSERT INTO services
(id, name, description, duration_minutes, price)
VALUES
(1, 'Замена масла', 'Замена моторного масла', 60, 2500),
(2, 'Диагностика двигателя', 'Компьютерная диагностика', 45, 1800),
(3, 'Замена тормозных колодок', 'Замена передних тормозных колодок', 90, 4000),
(4, 'Развал-схождение', 'Регулировка углов установки колес', 60, 3000);

-- Тестовые записи
INSERT INTO appointments
(id, client_name, client_phone, master_id, starts_at, ends_at, status)
VALUES
(1, 'Александр Смирнов', '+79004444444', 1,
 '2026-11-24 10:00', '2026-11-24 12:00', 'completed'),
(2, 'Мария Кузнецова', '+79005555555', 2,
 '2026-12-01 13:00', '2026-12-01 14:00', 'confirmed'),
(3, 'Иван Васильев', '+79006666666', 3,
 '2026-12-01 15:00', '2026-12-01 16:00', 'planned');

-- Услуги в записях
INSERT INTO appointment_services
(appointment_id, service_id, price_at_booking, duration_at_booking)
VALUES
(1, 1, 2500, 60),
(1, 2, 1800, 45),
(2, 3, 4000, 90),
(3, 4, 3000, 60);

-- Фактически выполненный заказ
INSERT INTO work_orders (id, appointment_id, notes)
VALUES
(1, 1, 'Работы выполнены успешно');

-- Выполненные работы и ставки мастеров на момент выполнения
INSERT INTO work_order_items
(id, work_order_id, service_id, master_id, price, commission_percent)
VALUES
(1, 1, 1, 1, 2500, 30),
(2, 1, 2, 1, 1800, 30);

COMMIT;
