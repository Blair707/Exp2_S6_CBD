-- CASO 1: Reportes de
-- Tarjetas con actividad durante el año anterior.
-- "Avance en Efectivo" o "Super Avance en Efectivo".
-- Cantidad minima solicitada con variable de sustitucion.

-- Se deben agregar comentarios que expliquen la logica de cada consulta o filtro


SELECT  INITCAP(c.pnombre || ' ' || c.appaterno || NVL2(c.apmaterno, ' ' || c.apmaterno, NULL))
                                                        AS "Nombre Cliente",
        TO_CHAR(c.numrun, 'FM99G999G999', 'NLS_NUMERIC_CHARACTERS='',.''')
            || '-' || UPPER(c.dvrun)                    AS "RUT Cliente",
        TO_CHAR(c.fecha_inscripcion, 'MON-YYYY', 'NLS_DATE_LANGUAGE=SPANISH')
                                                        AS "Fecha Inscripción",
        CASE
            WHEN c.cod_region IN (1, 2, 3, 4, 15)       THEN 'Zona Norte'
            WHEN c.cod_region IN (5, 6, 7, 8, 13, 16)   THEN 'Zona Centro'
            WHEN c.cod_region IN (9, 10, 11, 12, 14)    THEN 'Zona Sur'
            ELSE 'Sin Clasificar'
        END                                             AS "Zona cliente",
        tc.nombre_tipo_cliente                          AS "Tipo cliente",
        COUNT(tt.nro_transaccion)                       AS "Transacciones",
        t.nro_tarjeta                                   AS "Número tarjeta",
        TO_CHAR(t.cupo_compra, 'FML999G999G999',
                'NLS_NUMERIC_CHARACTERS='',.'' NLS_CURRENCY=''$''')
                                                        AS "Cupo compra",
        TO_CHAR(t.cupo_disp_compra, 'FML999G999G999',
                'NLS_NUMERIC_CHARACTERS='',.'' NLS_CURRENCY=''$''')
                                                        AS "Cupo disponible",
        NVL(ROUND(t.cupo_disp_compra / NULLIF(t.cupo_compra, 0) * 100), 0)
                                                        AS "Disponibilidad %"
FROM    cliente c
        JOIN tarjeta_cliente t
             ON t.numrun = c.numrun
        JOIN transaccion_tarjeta_cliente tt
             ON tt.nro_tarjeta = t.nro_tarjeta
        JOIN tipo_cliente tc
             ON tc.cod_tipo_cliente = c.cod_tipo_cliente
WHERE   tt.fecha_transaccion >= TRUNC(ADD_MONTHS(SYSDATE, -12), 'YYYY')
AND     tt.fecha_transaccion <  TRUNC(SYSDATE, 'YYYY')
AND     t.nro_tarjeta IN (
            -- Condición 1: tarjetas con la cantidad minima de transacciones
            SELECT  tt1.nro_tarjeta
            FROM    transaccion_tarjeta_cliente tt1
            WHERE   tt1.fecha_transaccion >= TRUNC(ADD_MONTHS(SYSDATE, -12), 'YYYY')
            AND     tt1.fecha_transaccion <  TRUNC(SYSDATE, 'YYYY')
            GROUP BY tt1.nro_tarjeta
            HAVING  COUNT(*) >= &&cant_min_transacciones
            INTERSECT
            -- Condición 2: tarjetas con al menos un Avance o Super Avance en Efectivo
            SELECT  tt2.nro_tarjeta
            FROM    transaccion_tarjeta_cliente tt2
                    JOIN tipo_transaccion_tarjeta ttt
                         ON ttt.cod_tptran_tarjeta = tt2.cod_tptran_tarjeta
            WHERE   tt2.fecha_transaccion >= TRUNC(ADD_MONTHS(SYSDATE, -12), 'YYYY')
            AND     tt2.fecha_transaccion <  TRUNC(SYSDATE, 'YYYY')
            AND     UPPER(ttt.nombre_tptran_tarjeta) LIKE '%AVANCE EN EFECTIVO%'
        )
GROUP BY c.numrun, c.dvrun, c.pnombre, c.appaterno, c.apmaterno,
         c.fecha_inscripcion, c.cod_region, tc.nombre_tipo_cliente,
         t.nro_tarjeta, t.cupo_compra, t.cupo_disp_compra
HAVING  COUNT(tt.nro_transaccion) >= &&cant_min_transacciones
ORDER BY "Transacciones" DESC, "Zona cliente" ASC, "Nombre Cliente" ASC;

UNDEFINE cant_min_transacciones



-- CASO 2: Resumen de Compra
-- Clientes inscritos en los 10 años anteriores (sin el
--     actual) y que posean al menos una tarjeta BCARD (INNER JOIN).
-- Montos solo del año anterior (LEFT JOIN con el filtro
-- de fecha en el ON, para que el cliente sin transacciones quede con $0).

-- Limpieza para volver a ejecutar el proceso
DELETE FROM resumen_compra_avance_puntos;

INSERT INTO resumen_compra_avance_puntos
       (run_cliente, nombre_cliente, monto_compras_avances,
        categorizacion_cliente, puntos)
SELECT  TO_CHAR(c.numrun, 'FM09G999G999', 'NLS_NUMERIC_CHARACTERS='',.''')
            || '-' || LOWER(c.dvrun)                    AS run_cliente,
        INITCAP(c.pnombre || ' ' || NVL(c.snombre, '') || ' '
                || c.appaterno || ' ' || NVL(c.apmaterno, ''))
                                                        AS nombre_cliente,
        TO_CHAR(NVL(SUM(tt.monto_total_transaccion), 0), 'FML999G999G999',
                'NLS_NUMERIC_CHARACTERS='',.'' NLS_CURRENCY=''$''')
                                                        AS monto_compras_avances,
        CASE
            WHEN NVL(SUM(tt.monto_total_transaccion), 0) <=     99999 THEN 'SIN CATEGORIA'
            WHEN NVL(SUM(tt.monto_total_transaccion), 0) <=   1000000 THEN 'BRONCE'
            WHEN NVL(SUM(tt.monto_total_transaccion), 0) <=   4000000 THEN 'PLATA'
            WHEN NVL(SUM(tt.monto_total_transaccion), 0) <=   8000000 THEN 'SILVER'
            WHEN NVL(SUM(tt.monto_total_transaccion), 0) <=  15000000 THEN 'GOLD'
            ELSE 'PLATINUM'
        END                                             AS categorizacion_cliente,
        0                                               AS puntos
FROM    cliente c
        JOIN tarjeta_cliente t
             ON t.numrun = c.numrun
        LEFT JOIN transaccion_tarjeta_cliente tt
             ON  tt.nro_tarjeta = t.nro_tarjeta
             AND tt.fecha_transaccion >= TRUNC(ADD_MONTHS(SYSDATE, -12), 'YYYY')
             AND tt.fecha_transaccion <  TRUNC(SYSDATE, 'YYYY')
WHERE   c.fecha_inscripcion >= TRUNC(ADD_MONTHS(SYSDATE, -120), 'YYYY')
AND     c.fecha_inscripcion <  TRUNC(SYSDATE, 'YYYY')
GROUP BY c.numrun, c.dvrun, c.pnombre, c.snombre, c.appaterno, c.apmaterno;

COMMIT;

-- Verificación del Caso 2: Ordenado por nombre de cliente
SELECT  run_cliente, nombre_cliente, monto_compras_avances,
        categorizacion_cliente, puntos
FROM    resumen_compra_avance_puntos
ORDER BY nombre_cliente ASC;



-- CASO 3: Calculo de Puntos
-- 250 puntos por cada $10.000 acumulados (proporcional, redondeado).
-- Valor de puntos: subconsulta CORRELACIONADA en la clausula SET.
-- Clientes con tarjeta de cupo >= $1.000.000: subconsulta en el WHERE.
-- Solo categorias distintas de "SIN CATEGORIA"; el resto conserva 0.
-- El RUN se obtiene desde run_cliente quitando puntos y digito verificador.


UPDATE resumen_compra_avance_puntos r
SET    r.puntos = NVL((
           SELECT  ROUND(SUM(tt.monto_total_transaccion) / 10000 * 250)
           FROM    tarjeta_cliente t
                   JOIN transaccion_tarjeta_cliente tt
                        ON tt.nro_tarjeta = t.nro_tarjeta
           WHERE   t.numrun = TO_NUMBER(REPLACE(SUBSTR(r.run_cliente, 1,
                                   INSTR(r.run_cliente, '-') - 1), '.', ''))
           AND     tt.fecha_transaccion >= TRUNC(ADD_MONTHS(SYSDATE, -12), 'YYYY')
           AND     tt.fecha_transaccion <  TRUNC(SYSDATE, 'YYYY')
           GROUP BY t.numrun
       ), 0)
WHERE  r.categorizacion_cliente <> 'SIN CATEGORIA'
AND    TO_NUMBER(REPLACE(SUBSTR(r.run_cliente, 1,
            INSTR(r.run_cliente, '-') - 1), '.', ''))
       IN (SELECT tc.numrun
           FROM   tarjeta_cliente tc
           WHERE  tc.cupo_compra >= 1000000);

COMMIT;

-- Verificación del Caso 3: Ordenado por nombre de cliente
SELECT  run_cliente, nombre_cliente, monto_compras_avances,
        categorizacion_cliente, puntos
FROM    resumen_compra_avance_puntos
ORDER BY nombre_cliente ASC;
