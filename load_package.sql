-- Load one package spec and its body from separate files.
--
-- Run from the git root:
--   sqlplus user@DEV @load_package.sql ODM_DBA ODM_WELL_PKG
--   sqlplus user@DEV @load_package.sql ODM_DBA OWM_WELL_LOAD_PKG
--
-- Connect as the schema you want to compile into.
-- This compiles that package. Do not point it at production unless you
-- intend to recompile the object there.
--
-- Files:
--   <SCHEMA>/Packages/<PACKAGE>.pks
--   <SCHEMA>/PackageBodies/<PACKAGE>.pkb

SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK OFF
SET HEADING OFF
SET UNDERLINE OFF
SET PAGESIZE 0
SET LINESIZE 200
SET TRIMSPOOL ON
SET TRIMOUT ON
SET TAB OFF
SET DEFINE ON
SET TERMOUT ON
WHENEVER SQLERROR EXIT FAILURE
WHENEVER OSERROR CONTINUE

SET TERMOUT OFF
COLUMN schema_up FORMAT A128
COLUMN schema_up NEW_VALUE schema_owner
COLUMN pkg_up FORMAT A128
COLUMN pkg_up NEW_VALUE package_name
SELECT UPPER(TRIM('&1')) AS schema_up,
       UPPER(TRIM('&2')) AS pkg_up
  FROM dual;
SET TERMOUT ON

BEGIN
  IF NOT REGEXP_LIKE('&schema_owner', '^[A-Z][A-Z0-9_]*$')
     OR NOT REGEXP_LIKE('&package_name', '^[A-Z][A-Z0-9_$#]*$') THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Usage: @load_package.sql SCHEMA PACKAGE  example: @load_package.sql ODM_DBA ODM_WELL_PKG');
  END IF;
END;
/

PROMPT Loading &schema_owner..&package_name
PROMPT   @&schema_owner/Packages/&package_name..pks
PROMPT   @&schema_owner/PackageBodies/&package_name..pkb

SET TERMOUT OFF
SPOOL _load_one_tmp.sql
PROMPT SET DEFINE OFF
PROMPT SET SQLBLANKLINES ON
PROMPT SET ECHO OFF
PROMPT SET FEEDBACK ON
PROMPT WHENEVER SQLERROR EXIT SQL.SQLCODE
PROMPT @"&schema_owner/Packages/&package_name..pks"
PROMPT SHOW ERRORS
PROMPT @"&schema_owner/PackageBodies/&package_name..pkb"
PROMPT SHOW ERRORS
PROMPT PROMPT Load finished for &package_name
SPOOL OFF
SET TERMOUT ON

@_load_one_tmp.sql

SET DEFINE ON
HOST if exist _load_one_tmp.sql del /q _load_one_tmp.sql
EXIT
