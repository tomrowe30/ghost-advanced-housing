-- ============================================================
--  qb-housing  ·  SQL Schema
--  Run this once in your database before starting the resource
-- ============================================================

CREATE TABLE IF NOT EXISTS `player_houses` (
    `id`         INT          NOT NULL AUTO_INCREMENT,
    `property`   VARCHAR(64)  NOT NULL,          -- Config.Properties key
    `owner`      VARCHAR(64)  NOT NULL,          -- citizenid
    `furniture`  LONGTEXT     DEFAULT NULL,      -- JSON array of placed props
    `keys`       LONGTEXT     DEFAULT NULL,      -- JSON array of citizenids
    `created_at` TIMESTAMP    DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_property` (`property`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
