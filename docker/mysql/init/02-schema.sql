-- =============================================================================
-- FILE: docker/mysql/init/02-schema.sql
-- PURPOSE: Sample schema for the demo `widgets` resource the backend API
--          exposes at GET /api/widgets. Replace with your real application
--          schema — this exists so the sample app is runnable end-to-end
--          out of the box, not left as a placeholder.
-- =============================================================================
USE appdb;

CREATE TABLE IF NOT EXISTS widgets (
  id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(255) NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO widgets (name) VALUES ('Sample Widget A'), ('Sample Widget B');
