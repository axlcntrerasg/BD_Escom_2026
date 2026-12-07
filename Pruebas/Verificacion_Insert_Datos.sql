--Proyecto final Bases de Datos: SGBD Hospital
--Verificacion: cuantos registros tiene cada tabla despues de cargar los datos de prueba
--La columna esperados es lo que debe salir si se corrio el script 02 sin cambios

USE HospitalDB;
GO

SELECT 'USUARIO' AS tabla, COUNT(*) AS registros, 55 AS esperados FROM USUARIO
UNION ALL
SELECT 'ESPECIALIDAD' AS tabla, COUNT(*) AS registros, 10 AS esperados FROM ESPECIALIDAD
UNION ALL
SELECT 'CONSULTORIO' AS tabla, COUNT(*) AS registros, 20 AS esperados FROM CONSULTORIO
UNION ALL
SELECT 'MEDICAMENTO' AS tabla, COUNT(*) AS registros, 15 AS esperados FROM MEDICAMENTO
UNION ALL
SELECT 'SERVICIO' AS tabla, COUNT(*) AS registros, 10 AS esperados FROM SERVICIO
UNION ALL
SELECT 'EMPLEADO' AS tabla, COUNT(*) AS registros, 42 AS esperados FROM EMPLEADO
UNION ALL
SELECT 'DOCTOR' AS tabla, COUNT(*) AS registros, 40 AS esperados FROM DOCTOR
UNION ALL
SELECT 'PACIENTE' AS tabla, COUNT(*) AS registros, 12 AS esperados FROM PACIENTE
UNION ALL
SELECT 'HISTORIAL_MEDICO' AS tabla, COUNT(*) AS registros, 14 AS esperados FROM HISTORIAL_MEDICO
UNION ALL
SELECT 'CITA' AS tabla, COUNT(*) AS registros, 25 AS esperados FROM CITA
UNION ALL
SELECT 'CANCELACION' AS tabla, COUNT(*) AS registros, 11 AS esperados FROM CANCELACION
UNION ALL
SELECT 'RECETA' AS tabla, COUNT(*) AS registros, 10 AS esperados FROM RECETA
UNION ALL
SELECT 'RECETA_MEDICAMENTO' AS tabla, COUNT(*) AS registros, 17 AS esperados FROM RECETA_MEDICAMENTO
UNION ALL
SELECT 'PAGO_CITA' AS tabla, COUNT(*) AS registros, 20 AS esperados FROM PAGO_CITA
UNION ALL
SELECT 'TICKET' AS tabla, COUNT(*) AS registros, 10 AS esperados FROM TICKET
UNION ALL
SELECT 'PAGO_SERVICIO' AS tabla, COUNT(*) AS registros, 11 AS esperados FROM PAGO_SERVICIO
UNION ALL
SELECT 'PAGO_MEDICAMENTO' AS tabla, COUNT(*) AS registros, 12 AS esperados FROM PAGO_MEDICAMENTO
UNION ALL
SELECT 'TICKET_CITA' AS tabla, COUNT(*) AS registros, 20 AS esperados FROM TICKET_CITA
UNION ALL
SELECT 'BITACORA_HISTORIAL_CITA' AS tabla, COUNT(*) AS registros, 65 AS esperados FROM BITACORA_HISTORIAL_CITA;
GO

--Medicamentos de las recetas con su duracion (columna nueva)
SELECT folio_receta, medicamento, dosis, duracion
FROM RECETA_MEDICAMENTO
ORDER BY folio_receta;
GO
