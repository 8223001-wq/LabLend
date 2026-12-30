-- LabLend | Wasmer MySQL 8.4 | Structure only. Select an empty database before import.
SET NAMES utf8mb4;

CREATE TABLE `roles` (
  `id` tinyint NOT NULL,
  `name` varchar(24) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `name` (`name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `users` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `role_id` tinyint NOT NULL,
  `full_name` varchar(120) NOT NULL,
  `student_id` varchar(32) DEFAULT NULL,
  `email` varchar(254) NOT NULL,
  `password_hash` varchar(255) NOT NULL,
  `verified_at` datetime NOT NULL,
  `enabled` tinyint(1) NOT NULL DEFAULT '1',
  PRIMARY KEY (`id`),
  UNIQUE KEY `email` (`email`),
  UNIQUE KEY `student_id` (`student_id`),
  KEY `role_id` (`role_id`),
  CONSTRAINT `users_ibfk_1` FOREIGN KEY (`role_id`) REFERENCES `roles` (`id`),
  CONSTRAINT `users_chk_1` CHECK ((((`role_id` = 1) and (`student_id` is not null)) or ((`role_id` <> 1) and (`student_id` is null))))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `email_verifications` (
  `email` varchar(254) NOT NULL,
  `code_hash` varchar(255) NOT NULL,
  `attempts` tinyint unsigned NOT NULL DEFAULT '0',
  `expires_at` datetime NOT NULL,
  `consumed_at` datetime DEFAULT NULL,
  PRIMARY KEY (`email`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `sessions` (
  `token_hash` binary(32) NOT NULL,
  `user_id` bigint NOT NULL,
  `issued_at` datetime NOT NULL,
  `expires_at` datetime NOT NULL,
  `revoked_at` datetime DEFAULT NULL,
  PRIMARY KEY (`token_hash`),
  KEY `user_id` (`user_id`),
  CONSTRAINT `sessions_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`),
  CONSTRAINT `sessions_chk_1` CHECK ((`expires_at` = (`issued_at` + interval 24 hour)))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `labs` (
  `id` int NOT NULL AUTO_INCREMENT,
  `name` varchar(100) NOT NULL,
  `capacity` int NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `name` (`name`),
  CONSTRAINT `labs_chk_1` CHECK ((`capacity` > 0))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `lab_attendants` (
  `lab_id` int NOT NULL,
  `user_id` bigint NOT NULL,
  PRIMARY KEY (`lab_id`,`user_id`),
  KEY `user_id` (`user_id`),
  CONSTRAINT `lab_attendants_ibfk_1` FOREIGN KEY (`lab_id`) REFERENCES `labs` (`id`),
  CONSTRAINT `lab_attendants_ibfk_2` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `bays` (
  `id` int NOT NULL AUTO_INCREMENT,
  `lab_id` int NOT NULL,
  `code` varchar(32) NOT NULL,
  `capacity` int NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `lab_id` (`lab_id`,`code`),
  CONSTRAINT `bays_ibfk_1` FOREIGN KEY (`lab_id`) REFERENCES `labs` (`id`),
  CONSTRAINT `bays_chk_1` CHECK ((`capacity` > 0))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `categories` (
  `id` int NOT NULL AUTO_INCREMENT,
  `name` varchar(80) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `name` (`name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `equipment` (
  `id` int NOT NULL AUTO_INCREMENT,
  `bay_id` int NOT NULL,
  `category_id` int NOT NULL,
  `name` varchar(120) NOT NULL,
  `description` text,
  `specifications` text,
  `stock` int NOT NULL,
  PRIMARY KEY (`id`),
  KEY `bay_id` (`bay_id`),
  KEY `category_id` (`category_id`),
  CONSTRAINT `equipment_ibfk_1` FOREIGN KEY (`bay_id`) REFERENCES `bays` (`id`),
  CONSTRAINT `equipment_ibfk_2` FOREIGN KEY (`category_id`) REFERENCES `categories` (`id`),
  CONSTRAINT `equipment_chk_1` CHECK ((`stock` >= 0))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `availability_windows` (
  `id` int NOT NULL AUTO_INCREMENT,
  `equipment_id` int NOT NULL,
  `weekday_iso` tinyint NOT NULL,
  `opens` time NOT NULL,
  `closes` time NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `equipment_id` (`equipment_id`,`weekday_iso`,`opens`),
  CONSTRAINT `availability_windows_ibfk_1` FOREIGN KEY (`equipment_id`) REFERENCES `equipment` (`id`),
  CONSTRAINT `availability_windows_chk_1` CHECK ((`weekday_iso` between 1 and 7)),
  CONSTRAINT `availability_windows_chk_2` CHECK (((`opens` >= _utf8mb4'00:00:00') and (`opens` < `closes`) and (`closes` <= _utf8mb4'24:00:00')))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `loans` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `borrower_id` bigint NOT NULL,
  `equipment_id` int NOT NULL,
  `quantity` int NOT NULL,
  `pickup_at` datetime NOT NULL,
  `due_at` datetime NOT NULL,
  `picked_up_at` datetime DEFAULT NULL,
  `returned_at` datetime DEFAULT NULL,
  `status` enum('Upcoming','Active','Returned','Cancelled') NOT NULL DEFAULT 'Upcoming',
  PRIMARY KEY (`id`),
  KEY `borrower_schedule` (`borrower_id`,`status`,`pickup_at`,`due_at`),
  KEY `item_schedule` (`equipment_id`,`status`,`pickup_at`,`due_at`),
  CONSTRAINT `loans_ibfk_1` FOREIGN KEY (`borrower_id`) REFERENCES `users` (`id`),
  CONSTRAINT `loans_ibfk_2` FOREIGN KEY (`equipment_id`) REFERENCES `equipment` (`id`),
  CONSTRAINT `loans_chk_1` CHECK ((`quantity` > 0)),
  CONSTRAINT `loans_chk_2` CHECK ((`pickup_at` < `due_at`)),
  CONSTRAINT `loans_chk_3` CHECK ((((`status` in (_utf8mb4'Upcoming',_utf8mb4'Cancelled')) and (`picked_up_at` is null) and (`returned_at` is null)) or ((`status` = _utf8mb4'Active') and (`picked_up_at` is not null) and (`returned_at` is null)) or ((`status` = _utf8mb4'Returned') and (`picked_up_at` is not null) and (`returned_at` is not null) and (`returned_at` >= `picked_up_at`))))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `notifications` (
  `loan_id` bigint NOT NULL,
  `recipient_id` bigint NOT NULL,
  `event_type` enum('pickup','return') NOT NULL,
  `send_at` datetime NOT NULL,
  `sent_at` datetime DEFAULT NULL,
  PRIMARY KEY (`loan_id`,`recipient_id`,`event_type`),
  KEY `pending_notifications` (`sent_at`,`send_at`),
  KEY `recipient_id` (`recipient_id`),
  CONSTRAINT `notifications_ibfk_1` FOREIGN KEY (`loan_id`) REFERENCES `loans` (`id`),
  CONSTRAINT `notifications_ibfk_2` FOREIGN KEY (`recipient_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `login_limits` (
  `email_key` char(64) NOT NULL,
  `tries` int unsigned NOT NULL,
  `until_at` datetime NOT NULL,
  PRIMARY KEY (`email_key`),
  KEY `until_at` (`until_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE `first_admin_invite` (
  `id` tinyint NOT NULL,
  `email` varchar(254) NOT NULL,
  `key_hash` char(64) NOT NULL,
  `expires_at` datetime NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
