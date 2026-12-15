-- ============================================================================
-- ACTIVIDAD PRY2205 - SEMANA 8: APLICANDO CONTROL DE ACCESO A BASES DE DATOS

-- ORDEN DE EJECUCION:
-- 1) Ejecutar el BLOQUE 1 como SYS/SYSTEM para crear usuarios y roles.
-- 2) Ejecutar por separado el script oficial de creacion y poblacion del modelo
--    DBMS COLLEGE conectado como PRY2205_USER1 (usuario propietario).
-- 3) Ejecutar los BLOQUES 3, 4, 5 y 6 por usuario.
-- 4) Si usuarios/roles, sinonimos, secuencia o indices ya existen, revisar
--    antes de volver a ejecutar las sentencias CREATE correspondientes.
-- ============================================================================

-- BLOQUE 1. CONECTAR COMO SYS AS SYSDBA O SYSTEM (ADMINISTRADOR).
-- Crear usuarios, cuotas y roles. Si ya existen, no repetir los CREATE.
CREATE USER PRY2205_USER1 IDENTIFIED BY "User1_2026"
 DEFAULT TABLESPACE USERS TEMPORARY TABLESPACE TEMP QUOTA UNLIMITED ON USERS;
CREATE USER PRY2205_USER2 IDENTIFIED BY "User2_2026"
 DEFAULT TABLESPACE USERS TEMPORARY TABLESPACE TEMP QUOTA 100M ON USERS;
CREATE ROLE PRY2205_ROL_D;
CREATE ROLE PRY2205_ROL_P;
GRANT CREATE SESSION TO PRY2205_USER1;
GRANT CREATE TABLE, CREATE INDEX, CREATE VIEW TO PRY2205_ROL_D;
GRANT CREATE SYNONYM, CREATE PUBLIC SYNONYM TO PRY2205_ROL_D;
GRANT PRY2205_ROL_D TO PRY2205_USER1;
GRANT CREATE SESSION, CREATE SEQUENCE, CREATE PROCEDURE, CREATE ROLE,
 CREATE SYNONYM TO PRY2205_USER2;
GRANT PRY2205_ROL_P TO PRY2205_USER2;

-- PRECONDICION: las tablas y sus datos ya deben existir por el script externo.
-- BLOQUE 3. CONECTAR COMO PRY2205_USER1. Sinonimos publicos y permisos de datos.
-- Se concede a USER2 solo lectura en las fuentes e insercion/lectura en destino.
-- ============================================================================
CREATE PUBLIC SYNONYM S_PRESTAMO FOR PRY2205_USER1.PRESTAMO;
CREATE PUBLIC SYNONYM S_ALUMNO FOR PRY2205_USER1.ALUMNO;
CREATE PUBLIC SYNONYM S_LIBRO FOR PRY2205_USER1.LIBRO;
CREATE PUBLIC SYNONYM S_CARRERA FOR PRY2205_USER1.CARRERA;
CREATE PUBLIC SYNONYM S_DETALLE_PRESTAMO_MENSUAL
 FOR PRY2205_USER1.DETALLE_PRESTAMO_MENSUAL;
CREATE PUBLIC SYNONYM S_VALOR_MULTA_PRESTAMO
 FOR PRY2205_USER1.VALOR_MULTA_PRESTAMO;
CREATE PUBLIC SYNONYM S_REBAJA_MULTA FOR PRY2205_USER1.REBAJA_MULTA;
CREATE PUBLIC SYNONYM S_EJEMPLAR FOR PRY2205_USER1.EJEMPLAR;

GRANT SELECT ON PRESTAMO TO PRY2205_ROL_P;
GRANT SELECT ON ALUMNO TO PRY2205_ROL_P;
GRANT SELECT ON LIBRO TO PRY2205_ROL_P;
GRANT SELECT ON CARRERA TO PRY2205_ROL_P;
GRANT SELECT ON VALOR_MULTA_PRESTAMO TO PRY2205_ROL_P;
GRANT SELECT ON REBAJA_MULTA TO PRY2205_ROL_P;
GRANT SELECT ON EJEMPLAR TO PRY2205_ROL_P;
GRANT SELECT, INSERT ON DETALLE_PRESTAMO_MENSUAL TO PRY2205_ROL_P;

-- ============================================================================
-- BLOQUE 4. CONECTAR COMO PRY2205_USER2. CASO 2: informe mensual de detalle.
-- El periodo analizado es el mismo mes del año anterior al mes de ejecucion.
-- Ejemplo: mayo 2026 procesa prestamos iniciados durante mayo 2025.
-- ============================================================================
CREATE SEQUENCE SEQ_DET_PRESTAMO_MENSUAL
 START WITH 1 INCREMENT BY 1 NOCACHE NOCYCLE;

INSERT INTO S_DETALLE_PRESTAMO_MENSUAL
 (correlativo, fecha_proceso, prestamoid, libro, ejemplarid, alumno, carrera,
  dias_atraso_devolucion, valor_multa)
SELECT
 SEQ_DET_PRESTAMO_MENSUAL.NEXTVAL AS correlativo,
 TO_CHAR(SYSDATE, 'MM/YYYY') AS fecha_proceso,
 p.prestamoid AS prestamoid,
 SUBSTR(UPPER(l.nombre_libro), 1, 100) AS libro,
 p.ejemplarid AS ejemplarid,
 INITCAP(TRIM(a.nombre || ' ' || a.apaterno || ' ' || a.amaterno)) AS alumno,
 INITCAP(TRIM(c.descripcion)) AS carrera,
 GREATEST(NVL(TRUNC(p.fecha_entrega), TRUNC(SYSDATE))
          - TRUNC(p.fecha_termino), 0) AS dias_atraso_devolucion,
 ROUND(
   NVL((SELECT MIN(v.valor_multa)
        FROM S_VALOR_MULTA_PRESTAMO v
        WHERE GREATEST(NVL(TRUNC(p.fecha_entrega), TRUNC(SYSDATE))
                       - TRUNC(p.fecha_termino), 0)
              BETWEEN v.cant_dias_ini AND v.cant_dias_ter), 0)
   * (1 - NVL(r.porc_rebaja_multa, 0) / 100)
 ) AS valor_multa
FROM S_PRESTAMO p
JOIN S_ALUMNO a ON a.alumnoid = p.alumnoid
JOIN S_CARRERA c ON c.carreraid = a.carreraid
JOIN S_LIBRO l ON l.libroid = p.libroid
LEFT JOIN S_REBAJA_MULTA r ON r.carreraid = c.carreraid
WHERE p.fecha_inicio >= ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -12)
  AND p.fecha_inicio < ADD_MONTHS(TRUNC(SYSDATE, 'MM'), -11)
  AND p.fecha_entrega IS NOT NULL
  AND NOT EXISTS (
      SELECT 1
      FROM S_DETALLE_PRESTAMO_MENSUAL d
      WHERE d.prestamoid = p.prestamoid
        AND d.fecha_proceso = TO_CHAR(SYSDATE, 'MM/YYYY')
  )
ORDER BY p.prestamoid;
COMMIT;

-- Verificacion del informe detalle del mes actual.
SELECT correlativo AS "CORRELATIVO",
       fecha_proceso AS "FECHA_PROCESO",
       prestamoid AS "PRESTAMO",
       libro AS "LIBRO",
       ejemplarid AS "EJEMPLAR",
       alumno AS "ALUMNO",
       carrera AS "CARRERA",
       dias_atraso_devolucion AS "DIAS_ATRASO_DEVOLUCION",
       NVL(valor_multa, 0) AS "VALOR_MULTA"
FROM S_DETALLE_PRESTAMO_MENSUAL
WHERE fecha_proceso = TO_CHAR(SYSDATE, 'MM/YYYY')
ORDER BY correlativo;

-- ============================================================================
-- BLOQUE 5. CONECTAR COMO PRY2205_USER1. CASO 3.1: vista resumen mensual.
-- La vista resume DETALLE_PRESTAMO_MENSUAL por carrera y periodo. Se une ALUMNO
-- para calcular el total de alumnos matriculados en cada carrera.
-- ============================================================================
CREATE OR REPLACE VIEW VW_RESUMEN_PRESTAMO_MENSUAL AS
SELECT
 ROW_NUMBER() OVER (ORDER BY c.descripcion ASC, d.fecha_proceso ASC) AS correlativo,
 TO_CHAR(TO_DATE(d.fecha_proceso, 'MM/YYYY'), 'MM/YYYY') AS fecha_proceso,
 INITCAP(c.descripcion) AS carrera,
 COUNT(DISTINCT a.alumnoid) AS total_alumnos_carrera,
 COUNT(DISTINCT d.alumno) AS total_alumnos_solic_libro,
 COUNT(DISTINCT CASE WHEN d.dias_atraso_devolucion = 0 THEN d.alumno END)
   AS total_devol_en_plazo,
 COUNT(DISTINCT CASE WHEN d.dias_atraso_devolucion > 0 THEN d.alumno END)
   AS total_devol_fuera_plazo,
 ROUND(SUM(NVL(d.valor_multa, 0))) AS valor_total_multa
FROM S_CARRERA c
JOIN S_ALUMNO a ON a.carreraid = c.carreraid
LEFT JOIN S_DETALLE_PRESTAMO_MENSUAL d
 ON UPPER(TRIM(d.carrera)) = UPPER(TRIM(c.descripcion))
GROUP BY c.descripcion, d.fecha_proceso;

SELECT correlativo AS "CORRELATIVO",
       fecha_proceso AS "FECHA_PROCESO",
       carrera AS "CARRERA",
       total_alumnos_carrera AS "TOTAL_ALUMNOS_CARRERA",
       total_alumnos_solic_libro AS "TOTAL_ALUMNOS_SOLICITA_LIBRO",
       total_devol_en_plazo AS "TOTAL_DEVOL_EN_PLAZO",
       total_devol_fuera_plazo AS "TOTAL_DEVOL_FUERA_PLAZO",
       valor_total_multa AS "VALOR_TOTAL_MULTA"
FROM VW_RESUMEN_PRESTAMO_MENSUAL
ORDER BY carrera ASC;

-- ============================================================================
-- BLOQUE 6. CONECTAR COMO PRY2205_USER1. CASO 3.2: plan de ejecucion e indices.
-- Ejecutar Explain Plan antes y despues y comparar TABLE ACCESS / INDEX SCAN.
-- El optimizador puede preferir FULL SCAN si el volumen es pequeno; no se debe
-- afirmar que el indice fue usado sin comprobar DBMS_XPLAN.
-- ============================================================================
EXPLAIN PLAN FOR
SELECT * FROM VW_RESUMEN_PRESTAMO_MENSUAL ORDER BY carrera ASC;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

-- Indice compuesto de cobertura para agrupacion, conteos y sumatoria.
CREATE INDEX IDX_DET_PREST_CARR_ALUM
 ON DETALLE_PRESTAMO_MENSUAL
 (CARRERA, ALUMNO, DIAS_ATRASO_DEVOLUCION, VALOR_MULTA, FECHA_PROCESO);

-- Indice para el filtro por fecha de proceso y la identificacion del prestamo.
CREATE INDEX IDX_DET_PREST_FECHA
 ON DETALLE_PRESTAMO_MENSUAL (FECHA_PROCESO, PRESTAMOID);

BEGIN
 DBMS_STATS.GATHER_TABLE_STATS(
   ownname => USER,
   tabname => 'DETALLE_PRESTAMO_MENSUAL',
   estimate_percent => DBMS_STATS.AUTO_SAMPLE_SIZE,
   cascade => TRUE
 );
END;
/

EXPLAIN PLAN FOR
SELECT * FROM VW_RESUMEN_PRESTAMO_MENSUAL ORDER BY carrera ASC;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);

-- FIN DE LA SOLUCION


