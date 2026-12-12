-- =============================================================================
-- Name     : NDAMUKUNDA Gasana Elie
-- Student  : 20251SEN096 | Group C
-- Project  : Smart-Tega: Bus Overcrowding and Peak-Demand Monitor
-- Phase VI | Security 01: prc_search_stops (SQL injection protection, Task 6)
-- Purpose  : The only place in my code that builds SQL from text typed by a
--            user (dynamic SQL): "find stops whose name contains ..., sorted
--            by ...". This is exactly where SQL injection could happen
--            (report question 6), so it is protected in three ways:
--              1. the search text is passed as a BIND VARIABLE (USING), never
--                 glued into the SQL text, so  x' OR '1'='1  is only text
--              2. the sort column must be one of a fixed list (whitelist)
--              3. DBMS_ASSERT.SIMPLE_SQL_NAME checks it is a plain name
--            + the input length is limited to the column size.
-- Params   : IN  p_name_part  part of a stop name, e.g. 'sonatube'
--            IN  p_order_by   STOP_NAME, STOP_ID or LATITUDE
--            OUT p_found      number of stops found
-- Errors   : -20009 bad parameter (unknown sort column, text too long)
-- Run as   : GASANA_ADMIN in c_20251sen096_gasana_stega_db
-- =============================================================================
CREATE OR REPLACE PROCEDURE prc_search_stops (
  p_name_part  IN  VARCHAR2,
  p_order_by   IN  VARCHAR2 DEFAULT 'STOP_NAME',
  p_found      OUT PLS_INTEGER
)
IS
  c_max_show  CONSTANT PLS_INTEGER := 10;
  v_sort      VARCHAR2(30);
  v_sql       VARCHAR2(500);
  v_cur       SYS_REFCURSOR;
  v_id        stop.stop_id%TYPE;
  v_name      stop.stop_name%TYPE;
BEGIN
  p_found := 0;

  -- input size: never longer than the column it is compared with
  IF LENGTH(p_name_part) > 60 THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_bad_parameter,
      'Search text is too long (60 characters at most).');
  END IF;

  -- 2. whitelist: a column name can NOT be a bind variable, so only names
  --    from this list are accepted
  v_sort := UPPER(TRIM(p_order_by));
  IF v_sort NOT IN ('STOP_NAME', 'STOP_ID', 'LATITUDE') THEN
    RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_bad_parameter,
      'Cannot sort by "' || SUBSTR(p_order_by, 1, 40)
      || '". Use STOP_NAME, STOP_ID or LATITUDE.');
  END IF;
  -- 3. and Oracle confirms it is a simple SQL name (raises ORA-44003 if not)
  v_sort := DBMS_ASSERT.SIMPLE_SQL_NAME(v_sort);

  -- 1. the user's text only enters through the bind variable :name_part
  v_sql := 'SELECT stop_id, stop_name FROM stop '
        || 'WHERE UPPER(stop_name) LIKE ''%'' || UPPER(:name_part) || ''%'' '
        || 'ORDER BY ' || v_sort;

  OPEN v_cur FOR v_sql USING p_name_part;
  LOOP
    FETCH v_cur INTO v_id, v_name;
    EXIT WHEN v_cur%NOTFOUND;
    p_found := p_found + 1;
    IF p_found <= c_max_show THEN
      DBMS_OUTPUT.PUT_LINE('  stop ' || RPAD(v_id, 6) || v_name);
    END IF;
  END LOOP;
  CLOSE v_cur;

  DBMS_OUTPUT.PUT_LINE('  ' || p_found || ' stop(s) found for "' || p_name_part || '"');

EXCEPTION
  WHEN OTHERS THEN
    IF v_cur%ISOPEN THEN
      CLOSE v_cur;
    END IF;
    IF SQLCODE BETWEEN -20999 AND -20001 THEN
      RAISE;
    ELSE
      RAISE_APPLICATION_ERROR(pkg_smart_tega.c_err_unexpected,
        'prc_search_stops: ' || SQLERRM);
    END IF;
END prc_search_stops;
/
SHOW ERRORS PROCEDURE prc_search_stops
