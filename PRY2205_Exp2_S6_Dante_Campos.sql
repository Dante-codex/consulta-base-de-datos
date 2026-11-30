/*
===============================================================================
ACTIVIDAD SUMATIVA PRY2205 - SEMANA 6 (FORMA B)
===============================================================================
/*=============================================================================
  CASO 1: REPORTERÍA DE CLIENTES
  Objetivo:
  Mostrar tarjetas que durante el año calendario anterior
  
  INTERSECT identifica las tarjetas que cumplen ambas condiciones.
=============================================================================*/

ACCEPT cantidad_minima NUMBER PROMPT 'Ingrese la cantidad minima de transacciones: '

SELECT
    INITCAP(c.pnombre || ' ' || c.appaterno ||
            NVL2(c.apmaterno, ' ' || c.apmaterno, '')) AS "Nombre Cliente",

    TO_CHAR(c.numrun, 'FM99G999G999G990',
            'NLS_NUMERIC_CHARACTERS='',.''') || '-' ||
            UPPER(c.dvrun) AS "RUT Cliente",

    TO_CHAR(c.fecha_inscripcion, 'MM-YYYY') AS "Fecha Inscripción",

    CASE
        WHEN c.cod_region IN (1, 2, 3, 4, 15) THEN 'Norte'
        WHEN c.cod_region IN (5, 6, 7, 8, 13, 16) THEN 'Centro'
        WHEN c.cod_region IN (9, 10, 11, 12, 14) THEN 'Sur'
        ELSE 'Sin Clasificar'
    END AS "Zona Cliente",

    tc.nombre_tipo_cliente AS "Tipo Cliente",

    COUNT(tr.nro_transaccion) AS "Transacciones",

    ta.nro_tarjeta AS "Número Tarjeta",

    '$' || TO_CHAR(ta.cupo_compra, 'FM999G999G999G990',
                   'NLS_NUMERIC_CHARACTERS='',.''') AS "Cupo Compra",

    '$' || TO_CHAR(ta.cupo_disp_compra, 'FM999G999G999G990',
                   'NLS_NUMERIC_CHARACTERS='',.''') AS "Cupo Disponible",

    ROUND(
        NVL(ta.cupo_disp_compra / NULLIF(ta.cupo_compra, 0) * 100, 0)
    ) AS "Disponibilidad %"

FROM CLIENTE c
    INNER JOIN TARJETA_CLIENTE ta
        ON ta.numrun = c.numrun
    INNER JOIN TIPO_CLIENTE tc
        ON tc.cod_tipo_cliente = c.cod_tipo_cliente
    INNER JOIN TRANSACCION_TARJETA_CLIENTE tr
        ON tr.nro_tarjeta = ta.nro_tarjeta

WHERE tr.fecha_transaccion >= ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), -12)
  AND tr.fecha_transaccion < TRUNC(SYSDATE, 'YYYY')

  -- La subconsulta SET exige que la tarjeta cumpla las dos condiciones.
  AND ta.nro_tarjeta IN (
        SELECT tr1.nro_tarjeta
        FROM TRANSACCION_TARJETA_CLIENTE tr1
        WHERE tr1.fecha_transaccion >= ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), -12)
          AND tr1.fecha_transaccion < TRUNC(SYSDATE, 'YYYY')
        GROUP BY tr1.nro_tarjeta
        HAVING COUNT(*) >= &cantidad_minima

        INTERSECT

        SELECT tr2.nro_tarjeta
        FROM TRANSACCION_TARJETA_CLIENTE tr2
            INNER JOIN TIPO_TRANSACCION_TARJETA tt
                ON tt.cod_tptran_tarjeta = tr2.cod_tptran_tarjeta
        WHERE tr2.fecha_transaccion >= ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), -12)
          AND tr2.fecha_transaccion < TRUNC(SYSDATE, 'YYYY')
          AND tt.nombre_tptran_tarjeta IN
              ('Avance en Efectivo', 'Súper Avance en Efectivo')
        GROUP BY tr2.nro_tarjeta
  )

GROUP BY
    c.pnombre,
    c.appaterno,
    c.apmaterno,
    c.numrun,
    c.dvrun,
    c.fecha_inscripcion,
    c.cod_region,
    tc.nombre_tipo_cliente,
    ta.nro_tarjeta,
    ta.cupo_compra,
    ta.cupo_disp_compra

ORDER BY
    COUNT(tr.nro_transaccion) DESC,
    "Zona Cliente" ASC,
    "Nombre Cliente" ASC;


/*=============================================================================
  CASO 2: RESUMEN DE COMPRA
  Objetivo:
  Insertar en RESUMEN_COMPRA_AVANCE_PUNTOS a los clientes inscritos durante
  los diez años calendario anteriores y que tengan
  al menos una tarjeta BCARD.

  Se conservan los clientes sin transacciones del año anterior usando LEFT JOIN.
  Para esos clientes el monto acumulado queda en cero.
=============================================================================*/

-- Se elimina la carga anterior para evitar duplicar el resumen al ejecutar
-- nuevamente el proceso.
DELETE FROM RESUMEN_COMPRA_AVANCE_PUNTOS;

INSERT INTO RESUMEN_COMPRA_AVANCE_PUNTOS
    (RUN_CLIENTE,
     NOMBRE_CLIENTE,
     MONTO_COMPRAS_AVANCES,
     CATEGORIZACION_CLIENTE,
     PUNTOS)

SELECT
    -- RUN con puntos, guion y dígito verificador en minúscula.
    TO_CHAR(c.numrun, 'FM99G999G999G990',
            'NLS_NUMERIC_CHARACTERS='',.''') || '-' ||
            LOWER(c.dvrun) AS RUN_CLIENTE,

    INITCAP(
        TRIM(
            c.pnombre || ' ' ||
            NVL2(c.snombre, c.snombre || ' ', '') ||
            c.appaterno ||
            NVL2(c.apmaterno, ' ' || c.apmaterno, '')
        )
    ) AS NOMBRE_CLIENTE,

    -- Formato monetario solicitado para el monto acumulado.
    '$' || TO_CHAR(
        NVL(SUM(tr.monto_transaccion), 0),
        'FM999G999G999G990',
        'NLS_NUMERIC_CHARACTERS='',.'''
    ) AS MONTO_COMPRAS_AVANCES,

    -- Categorización según el monto anual acumulado.
    CASE
        WHEN NVL(SUM(tr.monto_transaccion), 0) <= 99999
            THEN 'SIN CATEGORIA'
        WHEN SUM(tr.monto_transaccion) <= 1000000
            THEN 'BRONCE'
        WHEN SUM(tr.monto_transaccion) <= 4000000
            THEN 'PLATA'
        WHEN SUM(tr.monto_transaccion) <= 8000000
            THEN 'SILVER'
        WHEN SUM(tr.monto_transaccion) <= 15000000
            THEN 'GOLD'
        ELSE 'PLATINUM'
    END AS CATEGORIZACION_CLIENTE,

    0 AS PUNTOS

FROM CLIENTE c
    INNER JOIN TARJETA_CLIENTE ta
        ON ta.numrun = c.numrun
    LEFT JOIN TRANSACCION_TARJETA_CLIENTE tr
        ON tr.nro_tarjeta = ta.nro_tarjeta
       AND tr.fecha_transaccion >= ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), -12)
       AND tr.fecha_transaccion < TRUNC(SYSDATE, 'YYYY')

WHERE c.fecha_inscripcion >= ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), -120)
  AND c.fecha_inscripcion < TRUNC(SYSDATE, 'YYYY')

GROUP BY
    c.numrun,
    c.dvrun,
    c.pnombre,
    c.snombre,
    c.appaterno,
    c.apmaterno;

-- Confirmar la eliminación e inserción del resumen.
COMMIT;


-- Verificación del Caso 2: los datos se muestran ordenados por nombre.
SELECT
    RUN_CLIENTE,
    NOMBRE_CLIENTE,
    MONTO_COMPRAS_AVANCES,
    CATEGORIZACION_CLIENTE,
    PUNTOS
FROM RESUMEN_COMPRA_AVANCE_PUNTOS
ORDER BY NOMBRE_CLIENTE ASC;


/*=============================================================================
  CASO 3: CÁLCULO DE PUNTOS
  Objetivo:
  Actualizar puntos solamente a clientes que:
  a) Tengan una categoría distinta de SIN CATEGORIA.
  b) Posean al menos una tarjeta con cupo de compra

=============================================================================*/

UPDATE RESUMEN_COMPRA_AVANCE_PUNTOS r
SET r.puntos = (
    SELECT
        ROUND(NVL(SUM(tr.monto_transaccion), 0) / 10000 * 250)
    FROM CLIENTE c
        INNER JOIN TARJETA_CLIENTE ta
            ON ta.numrun = c.numrun
        INNER JOIN TRANSACCION_TARJETA_CLIENTE tr
            ON tr.nro_tarjeta = ta.nro_tarjeta
    WHERE
        TO_CHAR(c.numrun, 'FM99G999G999G990',
                'NLS_NUMERIC_CHARACTERS='',.''') || '-' ||
                LOWER(c.dvrun) = r.run_cliente
        AND tr.fecha_transaccion >= ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), -12)
        AND tr.fecha_transaccion < TRUNC(SYSDATE, 'YYYY')
    GROUP BY c.numrun
)
WHERE r.categorizacion_cliente <> 'SIN CATEGORIA'
  AND EXISTS (
        SELECT 1
        FROM CLIENTE c2
            INNER JOIN TARJETA_CLIENTE ta2
                ON ta2.numrun = c2.numrun
        WHERE
            TO_CHAR(c2.numrun, 'FM99G999G999G990',
                    'NLS_NUMERIC_CHARACTERS='',.''') || '-' ||
                    LOWER(c2.dvrun) = r.run_cliente
          AND ta2.cupo_compra >= 1000000
  );

-- Confirmar la actualización de puntos.
COMMIT;


-- Verificación final del proceso de fidelización.
SELECT
    RUN_CLIENTE,
    NOMBRE_CLIENTE,
    MONTO_COMPRAS_AVANCES,
    CATEGORIZACION_CLIENTE,
    PUNTOS
FROM RESUMEN_COMPRA_AVANCE_PUNTOS
ORDER BY NOMBRE_CLIENTE ASC;


/*=============================================================================
  FIN DEL SCRIPT
=============================================================================*/
