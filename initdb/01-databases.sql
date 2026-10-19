-- Runs once, when the database volume is created. POSTGRES_DB makes
-- "clinical" (the production API); these are the other two.
CREATE DATABASE clinical_dev;
CREATE DATABASE hakim_web;

\connect clinical
CREATE EXTENSION IF NOT EXISTS vector;
\connect clinical_dev
CREATE EXTENSION IF NOT EXISTS vector;
