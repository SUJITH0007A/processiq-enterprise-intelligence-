-- ============================================================
-- ProcessIQ — Schema Creation
-- ============================================================
-- Creates the two logical schemas used throughout the platform:
--   staging   → raw CSV data lands here (TEXT columns, no constraints)
--   analytics → cleaned, typed, constrained production tables
--
-- Run this script first before any other DDL.
-- ============================================================

-- Drop existing schemas (cascade removes all dependent objects)
DROP SCHEMA IF EXISTS staging CASCADE;
DROP SCHEMA IF EXISTS analytics CASCADE;

-- Staging: raw CSV data with loose types
CREATE SCHEMA staging;
COMMENT ON SCHEMA staging IS 'Raw landing zone for CSV imports. All columns are TEXT.';

-- Analytics: production-quality tables with full constraints
CREATE SCHEMA analytics;
COMMENT ON SCHEMA analytics IS 'Cleaned, typed, and constrained production tables for analytics.';
