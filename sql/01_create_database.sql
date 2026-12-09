/* =====================================================================
   01_create_database.sql
   Purpose : Create the local database for the Coeur Mining MSHA case study
   Run in  : SSMS, connected to localhost (Windows Authentication)
   Safe to re-run: yes (every step checks whether it already exists)
   ===================================================================== */

-- 1. Create the database if it does not exist yet
IF DB_ID(N'MSHA_Safety') IS NULL
    CREATE DATABASE MSHA_Safety;
GO

-- 2. Simple recovery model: keeps the transaction log small during the
--    large file loads. Fine here because the database can always be
--    rebuilt from the raw MSHA files.
ALTER DATABASE MSHA_Safety SET RECOVERY SIMPLE;
GO

-- 3. Switch into the new database
USE MSHA_Safety;
GO

-- 4. Two schemas (folders for tables):
--    raw       = the three MSHA files loaded exactly as downloaded
--    analytics = cleaned tables and views built from raw, used by Claude
IF SCHEMA_ID(N'raw') IS NULL
    EXEC (N'CREATE SCHEMA raw');
GO
IF SCHEMA_ID(N'analytics') IS NULL
    EXEC (N'CREATE SCHEMA analytics');
GO

-- 5. Confirm what was created
SELECT
    DB_NAME()                                   AS database_name,
    recovery_model_desc                         AS recovery_model,
    (SELECT STRING_AGG(name, ', ')
       FROM sys.schemas
      WHERE name IN (N'raw', N'analytics'))     AS schemas_created
FROM sys.databases
WHERE name = DB_NAME();
GO
