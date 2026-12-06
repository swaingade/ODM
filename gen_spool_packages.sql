-- Extract every package into its own file.
-- Packages and package bodies stay in separate folders.
-- This script does not spool all source into one .sql file.
--
--   <SCHEMA>/Packages/<NAME>.pks
--   <SCHEMA>/PackageBodies/<NAME>.pkb
--
-- <SCHEMA>/load_all.sql is only a list of @file commands, not package source.
--
-- Examples:
--   ODM_DBA/Packages/ODM_WELL_PKG.pks
--   ODM_DBA/PackageBodies/ODM_WELL_PKG.pkb
--   ODM_DBA/PackageBodies/OWM_WELL_LOAD_PKG.pkb
--
-- Read-only against the database. It only selects source and writes
-- files on this machine. It does not compile or change database objects.
--
-- Run from the git root (the folder that contains, or will contain, ODM_DBA):
--   sqlplus user@PROD @gen_spool_packages.sql ODM_DBA
--
-- Windows:
--   sync_from_prod.bat user@PROD ODM_DBA
--
-- Connect as the schema owner, or as a user who can read that schema
-- in ALL_SOURCE. sqlplus prompts for the password. It is not stored here.
--
-- Load one package later (compile target, usually dev or test):
--   sqlplus user@DEV @load_package.sql ODM_DBA ODM_WELL_PKG
--
-- Review files before committing them. Package bodies can contain
-- credentials and company logic. Do not push this source to a public remote.
-- Objects dropped in the database are not deleted from disk.

SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK OFF
SET HEADING OFF
SET UNDERLINE OFF
SET PAGESIZE 0
SET LINESIZE 4200
SET TRIMSPOOL ON
SET TRIMOUT ON
SET TAB OFF
SET WRAP OFF
SET RECSEP OFF
SET DEFINE ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET TERMOUT ON
SET APPINFO gen_spool_packages
WHENEVER SQLERROR EXIT FAILURE
WHENEVER OSERROR CONTINUE

DEFINE schema_in = &1

SET TERMOUT OFF
COLUMN schema_up FORMAT A128
COLUMN schema_up NEW_VALUE schema_owner
SELECT UPPER(TRIM('&schema_in')) AS schema_up FROM dual;
SET TERMOUT ON

PROMPT Schema: &schema_owner
PROMPT Specs:  &schema_owner/Packages/*.pks
PROMPT Bodies: &schema_owner/PackageBodies/*.pkb

BEGIN
  IF NOT REGEXP_LIKE('&schema_owner', '^[A-Z][A-Z0-9_]*$') THEN
    RAISE_APPLICATION_ERROR(
      -20001,
      'Schema name must be a simple identifier, for example ODM_DBA.');
  END IF;
END;
/

SET TERMOUT OFF
COLUMN src_count FORMAT 999999
COLUMN src_count NEW_VALUE src_count
SELECT COUNT(*) AS src_count
  FROM (
        SELECT DISTINCT name, type
          FROM all_source
         WHERE owner = '&schema_owner'
           AND type IN ('PACKAGE', 'PACKAGE BODY')
           AND REGEXP_LIKE(name, '^[A-Z][A-Z0-9_$#]*$')
       );
SET TERMOUT ON
PROMPT Source objects: &src_count

BEGIN
  IF TO_NUMBER('&src_count') = 0 THEN
    RAISE_APPLICATION_ERROR(
      -20002,
      'No package source found for &schema_owner.. '
      || 'Connect as the owner or a user who can read ALL_SOURCE, '
      || 'and check the schema name.');
  END IF;
END;
/

PROMPT Current directory:
HOST cd

HOST if not exist &schema_owner\Packages mkdir &schema_owner\Packages
HOST if not exist &schema_owner\PackageBodies mkdir &schema_owner\PackageBodies

PROMPT Writing one file per package. This does not create a combined SQL file.

SET TERMOUT OFF
SPOOL _spool_each_package.sql
BEGIN
  DBMS_OUTPUT.PUT_LINE('-- Generated driver. Do not commit.');
  DBMS_OUTPUT.PUT_LINE('SET ECHO OFF');
  DBMS_OUTPUT.PUT_LINE('SET FEEDBACK OFF');
  DBMS_OUTPUT.PUT_LINE('SET HEADING OFF');
  DBMS_OUTPUT.PUT_LINE('SET UNDERLINE OFF');
  DBMS_OUTPUT.PUT_LINE('SET VERIFY OFF');
  DBMS_OUTPUT.PUT_LINE('SET TRIMSPOOL ON');
  DBMS_OUTPUT.PUT_LINE('SET TRIMOUT ON');
  DBMS_OUTPUT.PUT_LINE('SET PAGESIZE 0');
  DBMS_OUTPUT.PUT_LINE('SET LINESIZE 4200');
  DBMS_OUTPUT.PUT_LINE('SET WRAP OFF');
  DBMS_OUTPUT.PUT_LINE('SET TAB OFF');
  DBMS_OUTPUT.PUT_LINE('SET RECSEP OFF');
  DBMS_OUTPUT.PUT_LINE('SET DEFINE OFF');
  DBMS_OUTPUT.PUT_LINE('SET SERVEROUTPUT OFF');
  DBMS_OUTPUT.PUT_LINE('SET ARRAYSIZE 200');
  DBMS_OUTPUT.PUT_LINE('SET TERMOUT OFF');
  DBMS_OUTPUT.PUT_LINE('COLUMN src FORMAT A4000');

  FOR r IN (
    SELECT DISTINCT name, type
      FROM all_source
     WHERE owner = '&schema_owner'
       AND type IN ('PACKAGE', 'PACKAGE BODY')
       AND REGEXP_LIKE(name, '^[A-Z][A-Z0-9_$#]*$')
     ORDER BY name, type
  ) LOOP
    DECLARE
      v_dir VARCHAR2(200);
      v_ext VARCHAR2(4);
    BEGIN
      IF r.type = 'PACKAGE' THEN
        v_dir := '&schema_owner/Packages/';
        v_ext := 'pks';
      ELSE
        v_dir := '&schema_owner/PackageBodies/';
        v_ext := 'pkb';
      END IF;

      DBMS_OUTPUT.PUT_LINE('SET TERMOUT ON');
      DBMS_OUTPUT.PUT_LINE('PROMPT Extracting ' || r.type || ' ' || r.name);
      DBMS_OUTPUT.PUT_LINE('SET TERMOUT OFF');
      DBMS_OUTPUT.PUT_LINE('SPOOL ' || v_dir || r.name || '.' || v_ext);
      DBMS_OUTPUT.PUT_LINE('SELECT src');
      DBMS_OUTPUT.PUT_LINE('  FROM (');
      DBMS_OUTPUT.PUT_LINE('        SELECT -2 AS line, ''SET DEFINE OFF'' AS src FROM dual');
      DBMS_OUTPUT.PUT_LINE('        UNION ALL');
      DBMS_OUTPUT.PUT_LINE('        SELECT -1, ''SET SQLBLANKLINES ON'' FROM dual');
      DBMS_OUTPUT.PUT_LINE('        UNION ALL');
      DBMS_OUTPUT.PUT_LINE('        SELECT 0, ''CREATE OR REPLACE''');
      DBMS_OUTPUT.PUT_LINE('          FROM all_source');
      DBMS_OUTPUT.PUT_LINE('         WHERE owner = ''&schema_owner''');
      DBMS_OUTPUT.PUT_LINE('           AND name = ''' || r.name || '''');
      DBMS_OUTPUT.PUT_LINE('           AND type = ''' || r.type || '''');
      DBMS_OUTPUT.PUT_LINE('           AND line = 1');
      DBMS_OUTPUT.PUT_LINE('           AND INSTR(UPPER(SUBSTR(text, 1, 200)), ''CREATE OR REPLACE'') = 0');
      DBMS_OUTPUT.PUT_LINE('        UNION ALL');
      DBMS_OUTPUT.PUT_LINE('        SELECT line, RTRIM(RTRIM(text, CHR(10)), CHR(13))');
      DBMS_OUTPUT.PUT_LINE('          FROM all_source');
      DBMS_OUTPUT.PUT_LINE('         WHERE owner = ''&schema_owner''');
      DBMS_OUTPUT.PUT_LINE('           AND name = ''' || r.name || '''');
      DBMS_OUTPUT.PUT_LINE('           AND type = ''' || r.type || '''');
      DBMS_OUTPUT.PUT_LINE('       )');
      DBMS_OUTPUT.PUT_LINE(' ORDER BY line;');
      DBMS_OUTPUT.PUT_LINE('PROMPT /');
      DBMS_OUTPUT.PUT_LINE('SPOOL OFF');
    END;
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('SET TERMOUT ON');
  DBMS_OUTPUT.PUT_LINE('SET DEFINE ON');
  DBMS_OUTPUT.PUT_LINE('SET ECHO OFF');
  DBMS_OUTPUT.PUT_LINE('SET FEEDBACK OFF');
  DBMS_OUTPUT.PUT_LINE('SET HEADING OFF');
  DBMS_OUTPUT.PUT_LINE('SET SERVEROUTPUT ON SIZE UNLIMITED');
END;
/
SPOOL OFF
SET TERMOUT ON

@_spool_each_package.sql

SET DEFINE ON
SET TERMOUT ON
SET ECHO OFF
SET FEEDBACK OFF
SET HEADING OFF
SET VERIFY OFF
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR EXIT FAILURE

SET TERMOUT OFF
SPOOL &schema_owner/load_all.sql
BEGIN
  DBMS_OUTPUT.PUT_LINE('-- Load each package from its own file into the connected schema.');
  DBMS_OUTPUT.PUT_LINE('-- Run from the git root. Connect as the schema you want to compile into.');
  DBMS_OUTPUT.PUT_LINE('-- Do not run this against production unless you intend to recompile there.');
  DBMS_OUTPUT.PUT_LINE('--   sqlplus user@DEV @&schema_owner/load_all.sql');
  DBMS_OUTPUT.PUT_LINE('SET DEFINE OFF');
  DBMS_OUTPUT.PUT_LINE('SET SQLBLANKLINES ON');
  DBMS_OUTPUT.PUT_LINE('SET ECHO OFF');
  DBMS_OUTPUT.PUT_LINE('WHENEVER SQLERROR CONTINUE');
  DBMS_OUTPUT.PUT_LINE('PROMPT Loading package specs');

  FOR r IN (
    SELECT DISTINCT name
      FROM all_source
     WHERE owner = '&schema_owner'
       AND type = 'PACKAGE'
       AND REGEXP_LIKE(name, '^[A-Z][A-Z0-9_$#]*$')
     ORDER BY name
  ) LOOP
    DBMS_OUTPUT.PUT_LINE('PROMPT ' || r.name);
    DBMS_OUTPUT.PUT_LINE('@&schema_owner/Packages/' || r.name || '.pks');
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('PROMPT Loading package bodies');

  FOR r IN (
    SELECT DISTINCT name
      FROM all_source
     WHERE owner = '&schema_owner'
       AND type = 'PACKAGE BODY'
       AND REGEXP_LIKE(name, '^[A-Z][A-Z0-9_$#]*$')
     ORDER BY name
  ) LOOP
    DBMS_OUTPUT.PUT_LINE('PROMPT ' || r.name);
    DBMS_OUTPUT.PUT_LINE('@&schema_owner/PackageBodies/' || r.name || '.pkb');
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('PROMPT Recompiling invalid packages in the connected schema');
  DBMS_OUTPUT.PUT_LINE('@recompile_schema.sql');
  DBMS_OUTPUT.PUT_LINE('EXIT');
END;
/
SPOOL OFF
SET TERMOUT ON

HOST if exist _spool_each_package.sql del /q _spool_each_package.sql

PROMPT
PROMPT Wrote separate files only. No combined package SQL file was created.
PROMPT   &schema_owner/Packages/*.pks
PROMPT   &schema_owner/PackageBodies/*.pkb
PROMPT   &schema_owner/load_all.sql
PROMPT
PROMPT Load one package:
PROMPT   sqlplus user@DEV @load_package.sql &schema_owner PACKAGE_NAME
PROMPT
PROMPT Review the files before you commit them.
PROMPT Do not push package source to a public remote.
PROMPT   git add &schema_owner/Packages &schema_owner/PackageBodies &schema_owner/load_all.sql
PROMPT   git status
PROMPT   git commit -m "Sync &schema_owner packages from production"
PROMPT
PROMPT Packages removed in the database are still on disk. Compare the folder
PROMPT with the names in &schema_owner/load_all.sql before you commit.

EXIT
