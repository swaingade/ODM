-- Recompile invalid packages in the connected schema.
-- Two passes cover bodies that depend on other packages.
-- Called from <SCHEMA>/load_all.sql. Safe to run on its own:
--   sqlplus user@DEV @recompile_schema.sql

SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK OFF
SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR CONTINUE

PROMPT Recompiling invalid packages in the connected schema

BEGIN
  FOR pass IN 1 .. 2 LOOP
    FOR r IN (
      SELECT object_name, object_type
        FROM user_objects
       WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
         AND status = 'INVALID'
         AND REGEXP_LIKE(object_name, '^[A-Z][A-Z0-9_$#]*$')
       ORDER BY DECODE(object_type, 'PACKAGE', 1, 2), object_name
    ) LOOP
      BEGIN
        IF r.object_type = 'PACKAGE' THEN
          EXECUTE IMMEDIATE 'ALTER PACKAGE ' || r.object_name || ' COMPILE';
        ELSE
          EXECUTE IMMEDIATE 'ALTER PACKAGE ' || r.object_name || ' COMPILE BODY';
        END IF;
      EXCEPTION
        WHEN OTHERS THEN
          DBMS_OUTPUT.PUT_LINE(r.object_type || ' ' || r.object_name || ': ' || SQLERRM);
      END;
    END LOOP;
  END LOOP;
END;
/

SET HEADING ON
SET PAGESIZE 200
SET LINESIZE 120
SET FEEDBACK ON
COLUMN object_name FORMAT A45
COLUMN object_type FORMAT A20
PROMPT Invalid packages still present:
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_type IN ('PACKAGE', 'PACKAGE BODY')
   AND status <> 'VALID'
 ORDER BY object_type, object_name;
