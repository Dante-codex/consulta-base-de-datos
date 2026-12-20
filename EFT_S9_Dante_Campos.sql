/*
================================================================================
PRY2205 - EVALUACION FINAL TRANSVERSAL - SEMANA 9
PANGOPLIN | Solucion documentada
Oracle XE local | Tablespace USERS | Tablespace temporal TEMP

ORDEN GENERAL:
1. Ejecutar BLOQUE 1 conectado como SYS o SYSTEM (SYSDBA).
2. Conectarse como PRY2205_EFT y ejecutar el script de esquema/poblado
3. Conectarse como PRY2205_EFT y ejecutar BLOQUE 2.
4. Conectarse como PRY2205_EFT_DES y ejecutar BLOQUE 3.
5. Conectarse como PRY2205_EFT_CON y ejecutar BLOQUE 4.
6. Conectarse como PRY2205_EFT y ejecutar BLOQUE 5.

IMPORTANTE:
- En el BLOQUE 3 se solicita la fecha del proceso. Ingresar 01/03/2024
  para simular el periodo MARZO 2024 solicitado en el caso.
================================================================================

/* ============================================================================
   BLOQUE 1 - ADMINISTRADOR (SYS o SYSTEM)
   CASO 1: creacion de usuarios, roles y privilegios
   ============================================================================ */

-- Crear usuarios con espacio y cuota solicitados.
CREATE USER PRY2205_EFT
IDENTIFIED BY "EftOwner#2026A"
DEFAULT TABLESPACE USERS
TEMPORARY TABLESPACE TEMP
QUOTA 10M ON USERS;

CREATE USER PRY2205_EFT_DES
IDENTIFIED BY "DesUser#2026Ab"
DEFAULT TABLESPACE USERS
TEMPORARY TABLESPACE TEMP
QUOTA 10M ON USERS;

CREATE USER PRY2205_EFT_CON
IDENTIFIED BY "ConUser#2026Ab"
DEFAULT TABLESPACE USERS
TEMPORARY TABLESPACE TEMP
QUOTA 10M ON USERS;

-- Privilegios de conexion y construccion para el usuario propietario.
GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE,
      CREATE SYNONYM, CREATE PUBLIC SYNONYM
TO PRY2205_EFT;

-- Privilegios necesarios para que el usuario DES construya su proceso.
GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE, CREATE TRIGGER
TO PRY2205_EFT_DES;

-- El usuario de consulta solo necesita conectarse.
GRANT CREATE SESSION TO PRY2205_EFT_CON;

-- Roles para separar los accesos de desarrollo y consulta.
CREATE ROLE PRY2205_ROL_D;
CREATE ROLE PRY2205_ROL_C;

GRANT PRY2205_ROL_D TO PRY2205_EFT_DES;
GRANT PRY2205_ROL_C TO PRY2205_EFT_CON;


/* ============================================================================
   BLOQUE 2 - USUARIO PRY2205_EFT
   CASO 1: sinonimos y permisos de lectura para los roles
   Antes de este bloque, ejecutar como PRY2205_EFT el script entregado
   para crear y poblar el modelo.
   ============================================================================ */

SHOW USER;

-- Sinonimos publicos: permiten usar nombres alternativos desde otros usuarios.
CREATE OR REPLACE PUBLIC SYNONYM S_CLIENTE
FOR PRY2205_EFT.CLIENTE;

CREATE OR REPLACE PUBLIC SYNONYM S_TIPO_CLIENTE
FOR PRY2205_EFT.TIPO_CLIENTE;

CREATE OR REPLACE PUBLIC SYNONYM S_PROFESION_OFICIO
FOR PRY2205_EFT.PROFESION_OFICIO;

CREATE OR REPLACE PUBLIC SYNONYM S_COMUNA
FOR PRY2205_EFT.COMUNA;

CREATE OR REPLACE PUBLIC SYNONYM S_REGION
FOR PRY2205_EFT.REGION;

CREATE OR REPLACE PUBLIC SYNONYM S_TARJETA_CLIENTE
FOR PRY2205_EFT.TARJETA_CLIENTE;

CREATE OR REPLACE PUBLIC SYNONYM S_PAGO_MENSUAL
FOR PRY2205_EFT.PAGO_MENSUAL_TARJETA_CLIENTE;

CREATE OR REPLACE PUBLIC SYNONYM S_CUOTA_TARJETA
FOR PRY2205_EFT.CUOTA_TRANSAC_TARJETA_CLIENTE;

CREATE OR REPLACE PUBLIC SYNONYM S_COBRO_MENSUAL_TARJETA
FOR PRY2205_EFT.COBRO_MENSUAL_TARJETA;

-- Sinonimos privados: solo existen para el usuario propietario.
CREATE OR REPLACE SYNONYM P_CLIENTE
FOR PRY2205_EFT.CLIENTE;

CREATE OR REPLACE SYNONYM P_TARJETA_CLIENTE
FOR PRY2205_EFT.TARJETA_CLIENTE;

-- Acceso minimo a las tablas necesarias para construir los informes.
GRANT SELECT ON CLIENTE TO PRY2205_ROL_D, PRY2205_ROL_C;
GRANT SELECT ON TIPO_CLIENTE TO PRY2205_ROL_D, PRY2205_ROL_C;
GRANT SELECT ON PROFESION_OFICIO TO PRY2205_ROL_D, PRY2205_ROL_C;
GRANT SELECT ON COMUNA TO PRY2205_ROL_D, PRY2205_ROL_C;
GRANT SELECT ON REGION TO PRY2205_ROL_D, PRY2205_ROL_C;
GRANT SELECT ON TARJETA_CLIENTE TO PRY2205_ROL_D, PRY2205_ROL_C;
GRANT SELECT ON PAGO_MENSUAL_TARJETA_CLIENTE TO PRY2205_ROL_D, PRY2205_ROL_C;
GRANT SELECT ON CUOTA_TRANSAC_TARJETA_CLIENTE TO PRY2205_ROL_D, PRY2205_ROL_C;

-- DES debe insertar y consultar el resultado del Caso 2 y otorgar lectura a CON.
GRANT SELECT, INSERT ON COBRO_MENSUAL_TARJETA
TO PRY2205_EFT_DES WITH GRANT OPTION;

-- Comprobacion de sinonimos privados y publicos.
SELECT COUNT(*) AS TOTAL_CLIENTES_SINONIMO_PRIVADO FROM P_CLIENTE;
SELECT COUNT(*) AS TOTAL_CLIENTES_SINONIMO_PUBLICO FROM S_CLIENTE;


/* ============================================================================
   BLOQUE 3 - USUARIO PRY2205_EFT_DES
   CASO 2: informe de cobro mensual y carga DML en tabla existente
   Ejecutar con F5. Cuando se solicite, ingresar 01/03/2024.
   ============================================================================ */

SHOW USER;

-- La fecha se ingresa como parametro; no queda fija dentro de la consulta.
ACCEPT p_fecha_proceso CHAR FORMAT 'A10' PROMPT 'Ingrese fecha de proceso (DD/MM/YYYY), para marzo 2024: '

-- Carga del informe por tarjeta. Se utiliza INSERT ... SELECT, sinonimos,
-- joins, subconsultas, funciones de una fila, funciones de grupo y redondeo.
INSERT INTO S_COBRO_MENSUAL_TARJETA
(
    fecha_proceso,
    nro_tarjeta,
    run_cliente,
    nombre_cliente,
    cupo_total_asignado,
    cupo_disponible_antes_pago,
    valor_pago_mes,
    saldo_pago_mes_ant,
    valor_total_pagar_mes,
    cupo_disponible_dp_pago,
    fecha_ultimo_pago
)
SELECT
    TO_NUMBER(TO_CHAR(TO_DATE('&p_fecha_proceso','DD/MM/YYYY'),'YYYYMM')),
    t.nro_tarjeta,
    TO_CHAR(c.numrun,'FM99G999G999',
            'NLS_NUMERIC_CHARACTERS='',.''') || '-' || UPPER(c.dvrun),
    SUBSTR(INITCAP(TRIM(c.pnombre) || ' ' || TRIM(c.appaterno)),1,50),
    ROUND(t.cupo_compra + t.cupo_super_avance),
    ROUND(t.cupo_disp_compra + t.cupo_disp_sp_avance),
    ROUND(NVL(q.valor_mes, p.monto_total_pagar - NVL(pa.saldo_por_pagar,0))),
    ROUND(NVL(pa.saldo_por_pagar,0)),
    ROUND(NVL(q.valor_mes, p.monto_total_pagar - NVL(pa.saldo_por_pagar,0))
          + NVL(pa.saldo_por_pagar,0)),
    ROUND(t.cupo_disp_compra + t.cupo_disp_sp_avance
          + NVL(q.valor_mes, p.monto_total_pagar - NVL(pa.saldo_por_pagar,0))),
    NVL(ul.fecha_ultimo_pago, t.fecha_solic_tarjeta)
FROM S_TARJETA_CLIENTE t
JOIN S_CLIENTE c
  ON c.numrun = t.numrun
JOIN S_PAGO_MENSUAL p
  ON p.nro_tarjeta = t.nro_tarjeta
 AND p.anno_mes_pago =
     TO_NUMBER(TO_CHAR(TO_DATE('&p_fecha_proceso','DD/MM/YYYY'),'YYYYMM'))
LEFT JOIN
(
    SELECT nro_tarjeta, SUM(valor_cuota) AS valor_mes
    FROM S_CUOTA_TARJETA
    WHERE fecha_venc_cuota >= TRUNC(TO_DATE('&p_fecha_proceso','DD/MM/YYYY'),'MM')
      AND fecha_venc_cuota < ADD_MONTHS(TRUNC(TO_DATE('&p_fecha_proceso','DD/MM/YYYY'),'MM'),1)
    GROUP BY nro_tarjeta
) q
  ON q.nro_tarjeta = t.nro_tarjeta
LEFT JOIN S_PAGO_MENSUAL pa
  ON pa.nro_tarjeta = t.nro_tarjeta
 AND pa.anno_mes_pago =
     TO_NUMBER(TO_CHAR(ADD_MONTHS(TRUNC(TO_DATE('&p_fecha_proceso','DD/MM/YYYY'),'MM'),-1),'YYYYMM'))
LEFT JOIN
(
    SELECT nro_tarjeta, MAX(fecha_pago) AS fecha_ultimo_pago
    FROM S_PAGO_MENSUAL
    WHERE fecha_pago < ADD_MONTHS(TRUNC(TO_DATE('&p_fecha_proceso','DD/MM/YYYY'),'MM'),1)
      AND monto_pagado > 0
    GROUP BY nro_tarjeta
) ul
  ON ul.nro_tarjeta = t.nro_tarjeta
ORDER BY p.anno_mes_pago, t.nro_tarjeta;

COMMIT;

-- Entrega del permiso de lectura al usuario de consulta.
GRANT SELECT ON COBRO_MENSUAL_TARJETA TO PRY2205_EFT_CON;

-- Verificacion del informe generado.
SELECT
    fecha_proceso AS "PERIODO",
    run_cliente AS "RUT CLIENTE",
    nombre_cliente AS "NOMBRE CLIENTE",
    nro_tarjeta AS "NRO TARJETA",
    cupo_total_asignado AS "CUPO TOTAL",
    cupo_disponible_antes_pago AS "CUPO DISPONIBLE",
    valor_pago_mes AS "PAGO DEL MES",
    saldo_pago_mes_ant AS "SALDO ANTERIOR",
    valor_total_pagar_mes AS "TOTAL A PAGAR",
    cupo_disponible_dp_pago AS "CUPO DESPUES PAGO",
    TO_CHAR(fecha_ultimo_pago,'DD/MM/YYYY') AS "ULTIMO PAGO"
FROM S_COBRO_MENSUAL_TARJETA
WHERE fecha_proceso =
      TO_NUMBER(TO_CHAR(TO_DATE('&p_fecha_proceso','DD/MM/YYYY'),'YYYYMM'))
ORDER BY fecha_proceso, nro_tarjeta;


/* ============================================================================
   BLOQUE 4 - USUARIO PRY2205_EFT_CON
   CASO 2: consulta del informe con permisos otorgados
   ============================================================================ */

SHOW USER;

SELECT
    fecha_proceso AS "PERIODO",
    run_cliente AS "RUT CLIENTE",
    nombre_cliente AS "NOMBRE CLIENTE",
    nro_tarjeta AS "NRO TARJETA",
    valor_total_pagar_mes AS "TOTAL A PAGAR"
FROM S_COBRO_MENSUAL_TARJETA
ORDER BY fecha_proceso, nro_tarjeta;


/* ============================================================================
   BLOQUE 5 - USUARIO PRY2205_EFT
   CASO 3.1: vista de informacion completa de clientes
   CASO 3.2: indice y comparacion de planes de ejecucion
   ============================================================================ */

SHOW USER;

-- Vista con correlativo, formato de RUN, joins, funciones de caracteres,
-- conversion, nulos, condicion CASE, subconsulta, agrupacion y funcion de grupo.
CREATE OR REPLACE VIEW VW_INFO_CLIENTE_COMPLETA AS
SELECT
    ROW_NUMBER() OVER (ORDER BY c.numrun) AS nro_correlativo,
    TO_CHAR(c.numrun,'FM99G999G999',
            'NLS_NUMERIC_CHARACTERS='',.''') || '-' || UPPER(c.dvrun) AS run_cliente,
    INITCAP(TRIM(c.pnombre) || ' ' || TRIM(c.appaterno)) AS nombre_cliente,
    INITCAP(tc.nombre_tipo_cliente) AS nombre_tipo_cliente,
    NVL(INITCAP(po.nombre_prof_ofic),'SIN PROFESION') AS profesion,
    NVL(INITCAP(co.nombre_comuna),'SIN COMUNA') AS nombre_comuna,
    NVL(INITCAP(r.nombre_region),'SIN REGION') AS nombre_region,
    CASE
        WHEN c.cod_tipo_cliente BETWEEN 10 AND 20 THEN 'ALTO INGRESO'
        WHEN c.cod_tipo_cliente = 30 THEN 'MEDIO INGRESO'
        ELSE 'BAJO INGRESO'
    END AS segmento_ingreso,
    NVL(TO_CHAR(MIN(t.nro_tarjeta)),'SIN TARJETA') AS numero_tarjeta
FROM S_CLIENTE c
JOIN S_TIPO_CLIENTE tc
  ON tc.cod_tipo_cliente = c.cod_tipo_cliente
JOIN S_PROFESION_OFICIO po
  ON po.cod_prof_ofic = c.cod_prof_ofic
JOIN S_COMUNA co
  ON co.cod_region = c.cod_region
 AND co.cod_provincia = c.cod_provincia
 AND co.cod_comuna = c.cod_comuna
JOIN S_REGION r
  ON r.cod_region = c.cod_region
LEFT JOIN S_TARJETA_CLIENTE t
  ON t.numrun = c.numrun
WHERE c.cod_tipo_cliente IN
      (SELECT cod_tipo_cliente FROM S_TIPO_CLIENTE)
GROUP BY
    c.numrun,
    c.dvrun,
    c.pnombre,
    c.appaterno,
    c.cod_tipo_cliente,
    tc.nombre_tipo_cliente,
    po.nombre_prof_ofic,
    co.nombre_comuna,
    r.nombre_region
HAVING COUNT(DISTINCT c.numrun) > 0;

-- Permitir que CON consulte la vista final.
GRANT SELECT ON VW_INFO_CLIENTE_COMPLETA TO PRY2205_EFT_CON;

-- Comprobacion de la vista ordenada por correlativo.
SELECT *
FROM VW_INFO_CLIENTE_COMPLETA
ORDER BY nro_correlativo;


/* CASO 3.2 - Plan de ejecucion ANTES del indice */

EXPLAIN PLAN SET STATEMENT_ID = 'ANTES_INDICE'
FOR
SELECT *
FROM VW_INFO_CLIENTE_COMPLETA;

SELECT *
FROM TABLE(DBMS_XPLAN.DISPLAY(NULL,'ANTES_INDICE','BASIC +COST +PREDICATE'));


/* CASO 3.2 - Creacion del indice para la relacion tarjeta-cliente */

CREATE INDEX IDX_TARJETA_NUMRUN_NRO
ON TARJETA_CLIENTE (NUMRUN, NRO_TARJETA);

-- Actualizar estadisticas para que el optimizador considere el nuevo indice.
BEGIN
    DBMS_STATS.GATHER_TABLE_STATS(
        ownname => USER,
        tabname => 'TARJETA_CLIENTE',
        cascade => TRUE
    );
END;
/

-- Plan de ejecucion DESPUES del indice.
EXPLAIN PLAN SET STATEMENT_ID = 'DESPUES_INDICE'
FOR
SELECT *
FROM VW_INFO_CLIENTE_COMPLETA;

SELECT *
FROM TABLE(DBMS_XPLAN.DISPLAY(NULL,'DESPUES_INDICE','BASIC +COST +PREDICATE'));


/* ============================================================================
   FIN DE LA SOLUCION
   ============================================================================ */
