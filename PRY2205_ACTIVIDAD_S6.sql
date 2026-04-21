
ALTER SESSION SET nls_date_format = 'DD/MM/YYYY';

-- ======================================================
-- CASO 1: Recaudaciones
-- Crea tabla + INSERT con consulta que totaliza bonos del año anterior
-- ======================================================
DROP TABLE RECAUDACION_BONOS_MEDICOS CASCADE CONSTRAINTS;

CREATE TABLE RECAUDACION_BONOS_MEDICOS (
    RUT_MEDICO      VARCHAR2(20 BYTE),
    NOMBRE_MEDICO   VARCHAR2(100 BYTE),
    TOTAL_RECAUDADO NUMBER(10),
    UNIDAD_MEDICA   VARCHAR2(50 BYTE)
);

INSERT INTO RECAUDACION_BONOS_MEDICOS
SELECT 
    -- RUT completo con formato chileno (03.490.261-5)
    REGEXP_REPLACE(TO_CHAR(m.rut_med, 'FM00000000'), '([0-9]{2})([0-9]{3})([0-9]{3})', '\1.\2.\3') || '-' || m.dv_run AS RUT_MEDICO,
    -- Primer nombre + ambos apellidos
    m.pnombre || ' ' || m.apaterno || ' ' || m.amaterno AS NOMBRE_MEDICO,
    -- Total recaudado (suma de costos del año anterior)
    SUM(b.costo) AS TOTAL_RECAUDADO,
    -- Unidad médica
    u.nombre AS UNIDAD_MEDICA
FROM BONO_CONSULTA b
JOIN MEDICO m ON b.rut_med = m.rut_med
JOIN UNIDAD_CONSULTA u ON m.uni_id = u.uni_id
-- Restricción: solo año anterior (paramétrico)
WHERE EXTRACT(YEAR FROM b.fecha_bono) = EXTRACT(YEAR FROM SYSDATE) - 1
  -- Excluir cargos directivos (probidad)
  AND m.car_id NOT IN (100, 500, 600)
GROUP BY m.rut_med, m.dv_run, m.pnombre, m.apaterno, m.amaterno, u.nombre
-- Ordenamiento según requerimiento
ORDER BY TOTAL_RECAUDADO ASC;

-- Verificación
-- SELECT * FROM RECAUDACION_BONOS_MEDICOS;

-- ======================================================
-- CASO 2: Pérdidas por Especialidad
-- Consulta con subconsulta + operador SET (MINUS) para bonos no pagados
-- Incluye estado de cobro según año del bono más antiguo
-- ======================================================
SELECT 
    e.nombre AS "ESPECIALIDAD MEDICA",
    COUNT(*) AS "CANTIDAD BONOS",
    -- Formato exacto según Figura 4 ($58.292)
    TO_CHAR(SUM(b.costo), 'FM$999G999G999') AS "MONTO PÉRDIDA",
    -- Fecha del bono más antiguo (formato DD-MM-YYYY)
    TO_CHAR(MIN(b.fecha_bono), 'DD-MM-YYYY') AS "FECHA BONO",
    -- Condicional según año actual / año anterior
    CASE 
        WHEN EXTRACT(YEAR FROM MIN(b.fecha_bono)) >= EXTRACT(YEAR FROM SYSDATE) - 1 
            THEN 'COBRABLE' 
        ELSE 'INCOBRABLE' 
    END AS "ESTADO DE COBRO"
FROM ESPECIALIDAD_MEDICA e
JOIN BONO_CONSULTA b ON e.esp_id = b.esp_id
-- Subconsulta con operador SET (MINUS) para bonos NO registrados en PAGOS
WHERE b.id_bono IN (
    SELECT id_bono FROM BONO_CONSULTA
    MINUS
    SELECT id_bono FROM PAGOS
)
GROUP BY e.nombre
-- Ordenamiento requerido
ORDER BY "CANTIDAD BONOS" ASC, "MONTO PÉRDIDA" DESC;

-- ======================================================
-- CASO 3: Proyección Presupuestaria
-- Proceso en 2 etapas (Etapa 1: consulta + filtro / Etapa 2: INSERT)
-- Incluye pacientes de FONASA, Particulares y Fuerzas Armadas (incluso sin bonos)
-- ======================================================
-- Etapa 2: Limpiar tabla completa
DELETE FROM CANT_BONOS_PACIENTES_ANNIO;

-- Etapa 1 + Etapa 2: Consulta + INSERT directo
INSERT INTO CANT_BONOS_PACIENTES_ANNIO (
    ANNIO_CALCULO, PAC_RUN, DV_RUN, EDAD, 
    CANTIDAD_BONOS, MONTO_TOTAL_BONOS, SISTEMA_SALUD
)
SELECT 
    EXTRACT(YEAR FROM SYSDATE) AS ANNIO_CALCULO,
    p.pac_run AS PAC_RUN,
    p.dv_run AS DV_RUN,
    -- Edad actual (paramétrica)
    EXTRACT(YEAR FROM SYSDATE) - EXTRACT(YEAR FROM p.fecha_nacimiento) AS EDAD,
    -- Cantidad de bonos (0 si no tuvo en el año actual)
    COALESCE(COUNT(b.id_bono), 0) AS CANTIDAD_BONOS,
    -- Monto total (0 si no tuvo)
    COALESCE(SUM(b.costo), 0) AS MONTO_TOTAL_BONOS,
    -- Sistema de salud (solo FONASA, PARTICULARES, FUERZAS ARMADAS)
    ss.descripcion AS SISTEMA_SALUD
FROM PACIENTE p
JOIN SALUD sal ON p.sal_id = sal.sal_id
JOIN SISTEMA_SALUD ss ON sal.tipo_sal_id = ss.tipo_sal_id
-- LEFT JOIN solo bonos del año actual (paramétrico)
LEFT JOIN BONO_CONSULTA b 
    ON b.pac_run = p.pac_run 
   AND EXTRACT(YEAR FROM b.fecha_bono) = EXTRACT(YEAR FROM SYSDATE)
-- Solo los 3 sistemas requeridos
WHERE ss.tipo_sal_id IN ('F', 'P', 'FA')
GROUP BY p.pac_run, p.dv_run, p.fecha_nacimiento, ss.descripcion
-- Filtro requerido: cantidad de bonos <= promedio redondeado del año anterior
-- (subconsulta que obtiene la cantidad total de bonos del año anterior y calcula el promedio por paciente)
HAVING COALESCE(COUNT(b.id_bono), 0) <= (
    SELECT ROUND(AVG(cnt))
    FROM (
        SELECT COUNT(*) AS cnt
        FROM BONO_CONSULTA
        WHERE EXTRACT(YEAR FROM fecha_bono) = EXTRACT(YEAR FROM SYSDATE) - 1
        GROUP BY pac_run
    )
);

-- Verificación final
-- SELECT * FROM CANT_BONOS_PACIENTES_ANNIO ORDER BY ANNIO_CALCULO, PAC_RUN;

COMMIT;

-- ======================================================
-- FIN DEL SCRIPT

