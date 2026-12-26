-- LabLend | Run once in an empty hosted MySQL 8.0.16+ database.
-- Store timestamps in UTC. Weekly windows use campus local time.
SET NAMES utf8mb4;

CREATE TABLE roles (
  id TINYINT PRIMARY KEY,
  name VARCHAR(24) NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE users (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  role_id TINYINT NOT NULL,
  full_name VARCHAR(120) NOT NULL,
  student_id VARCHAR(32) UNIQUE,
  email VARCHAR(254) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  verified_at DATETIME NOT NULL,
  enabled BOOLEAN NOT NULL DEFAULT TRUE,
  FOREIGN KEY (role_id) REFERENCES roles(id),
  CHECK ((role_id = 1 AND student_id IS NOT NULL) OR
         (role_id <> 1 AND student_id IS NULL))
) ENGINE=InnoDB;

-- The API checks CAPTCHA and verifies the email before inserting a user.
CREATE TABLE email_verifications (
  email VARCHAR(254) PRIMARY KEY,
  code_hash VARCHAR(255) NOT NULL,
  attempts TINYINT UNSIGNED NOT NULL DEFAULT 0,
  expires_at DATETIME NOT NULL,
  consumed_at DATETIME
) ENGINE=InnoDB;

CREATE TABLE sessions (
  token_hash BINARY(32) PRIMARY KEY,
  user_id BIGINT NOT NULL,
  issued_at DATETIME NOT NULL,
  expires_at DATETIME NOT NULL,
  revoked_at DATETIME,
  FOREIGN KEY (user_id) REFERENCES users(id),
  CHECK (expires_at = DATE_ADD(issued_at, INTERVAL 24 HOUR))
) ENGINE=InnoDB;

CREATE TABLE labs (
  id INT PRIMARY KEY AUTO_INCREMENT,
  name VARCHAR(100) NOT NULL UNIQUE,
  capacity INT NOT NULL CHECK (capacity > 0)
) ENGINE=InnoDB;

CREATE TABLE lab_attendants (
  lab_id INT NOT NULL,
  user_id BIGINT NOT NULL,
  PRIMARY KEY (lab_id, user_id),
  FOREIGN KEY (lab_id) REFERENCES labs(id),
  FOREIGN KEY (user_id) REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE bays (
  id INT PRIMARY KEY AUTO_INCREMENT,
  lab_id INT NOT NULL,
  code VARCHAR(32) NOT NULL,
  capacity INT NOT NULL CHECK (capacity > 0),
  UNIQUE (lab_id, code),
  FOREIGN KEY (lab_id) REFERENCES labs(id)
) ENGINE=InnoDB;

CREATE TABLE categories (
  id INT PRIMARY KEY AUTO_INCREMENT,
  name VARCHAR(80) NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE equipment (
  id INT PRIMARY KEY AUTO_INCREMENT,
  bay_id INT NOT NULL,
  category_id INT NOT NULL,
  name VARCHAR(120) NOT NULL,
  description TEXT,
  specifications TEXT,
  stock INT NOT NULL CHECK (stock >= 0),
  FOREIGN KEY (bay_id) REFERENCES bays(id),
  FOREIGN KEY (category_id) REFERENCES categories(id)
) ENGINE=InnoDB;

CREATE TABLE availability_windows (
  id INT PRIMARY KEY AUTO_INCREMENT,
  equipment_id INT NOT NULL,
  weekday_iso TINYINT NOT NULL CHECK (weekday_iso BETWEEN 1 AND 7),
  opens TIME NOT NULL,
  closes TIME NOT NULL,
  UNIQUE (equipment_id, weekday_iso, opens),
  FOREIGN KEY (equipment_id) REFERENCES equipment(id),
  CHECK (opens >= '00:00:00' AND opens < closes AND closes <= '24:00:00')
) ENGINE=InnoDB;

-- API transactions must lock borrower and lab rows before checking
-- overlaps, peak stock and bay/lab capacity or editing availability.
CREATE TABLE loans (
  id BIGINT PRIMARY KEY AUTO_INCREMENT,
  borrower_id BIGINT NOT NULL,
  equipment_id INT NOT NULL,
  quantity INT NOT NULL CHECK (quantity > 0),
  pickup_at DATETIME NOT NULL,
  due_at DATETIME NOT NULL,
  picked_up_at DATETIME,
  returned_at DATETIME,
  status ENUM('Upcoming','Active','Returned','Cancelled') NOT NULL DEFAULT 'Upcoming',
  INDEX borrower_schedule (borrower_id, status, pickup_at, due_at),
  INDEX item_schedule (equipment_id, status, pickup_at, due_at),
  FOREIGN KEY (borrower_id) REFERENCES users(id),
  FOREIGN KEY (equipment_id) REFERENCES equipment(id),
  CHECK (pickup_at < due_at),
  CHECK ((status IN ('Upcoming','Cancelled') AND picked_up_at IS NULL AND returned_at IS NULL)
      OR (status = 'Active' AND picked_up_at IS NOT NULL AND returned_at IS NULL)
      OR (status = 'Returned' AND picked_up_at IS NOT NULL AND returned_at IS NOT NULL
          AND returned_at >= picked_up_at))
) ENGINE=InnoDB;

-- Schedule one reminder per recipient and event, one hour in advance.
CREATE TABLE notifications (
  loan_id BIGINT NOT NULL,
  recipient_id BIGINT NOT NULL,
  event_type ENUM('pickup','return') NOT NULL,
  send_at DATETIME NOT NULL,
  sent_at DATETIME,
  PRIMARY KEY (loan_id, recipient_id, event_type),
  INDEX pending_notifications (sent_at, send_at),
  FOREIGN KEY (loan_id) REFERENCES loans(id),
  FOREIGN KEY (recipient_id) REFERENCES users(id)
) ENGINE=InnoDB;

INSERT INTO roles (id,name) VALUES (1,'Student'),(2,'Lab Attendant'),(3,'Administrator');
INSERT INTO labs (id,name,capacity) VALUES
  (1,'Electronics Lab',10),(2,'Robotics Lab',8),(3,'Fabrication Lab',6),(4,'Media Lab',10);
INSERT INTO categories (id,name) VALUES
  (1,'Electronics'),(2,'Robotics'),(3,'Fabrication'),(4,'Media');

-- Rankings count loan records with status Active or Returned, grouped
-- by borrower_id or equipment_id. No duplicate analytics table is needed.
