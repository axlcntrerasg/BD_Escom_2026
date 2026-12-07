--Proyecto final Bases de Datos: SGBD Hospital
--Pruebas de los triggers (se corre despues del script 05)
--Parte 1: casos que deben fallar (cada uno en su propio lote con GO, el error no detiene el script)
--Parte 2: casos que deben funcionar (van dentro de BEGIN TRAN y ROLLBACK para no dejar cambios)
--Se usa el doctor 3 (Cardiologia, 07:00 a 14:00, costo 900) y el paciente 2

USE HospitalDB;
GO

--PARTE 1: CASOS QUE DEBEN FALLAR

--CITA: agendar en fecha pasada
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, costo, linea_pago)
VALUES (2, 3, DATEADD(DAY, -1, CAST(GETDATE() AS DATE)), '10:00', 900, 'LPPRUEBA0001');
GO

--CITA: agendar con menos de 48 horas
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, costo, linea_pago)
VALUES (2, 3, DATEADD(DAY, 1, CAST(GETDATE() AS DATE)), '10:00', 900, 'LPPRUEBA0002');
GO

--CITA: agendar a mas de 3 meses
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, costo, linea_pago)
VALUES (2, 3, DATEADD(MONTH, 4, CAST(GETDATE() AS DATE)), '10:00', 900, 'LPPRUEBA0003');
GO

--CITA: fuera del horario del doctor (el doctor 3 sale a las 14:00)
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, costo, linea_pago)
VALUES (2, 3, DATEADD(DAY, 5, CAST(GETDATE() AS DATE)), '15:00', 900, 'LPPRUEBA0004');
GO

--CITA: ultima hora de la jornada (13:30 si entra, 14:00 ya no porque termina a las 14:30)
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, costo, linea_pago)
VALUES (2, 3, DATEADD(DAY, 5, CAST(GETDATE() AS DATE)), '14:00', 900, 'LPPRUEBA0005');
GO

--CITA: hora que no es bloque de 30 minutos (falla el CHECK de la tabla)
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, costo, linea_pago)
VALUES (2, 3, DATEADD(DAY, 5, CAST(GETDATE() AS DATE)), '10:15', 900, 'LPPRUEBA0006');
GO

--CITA: el doctor ya tiene cita a esa hora (misma fecha y hora que la cita 12 del doctor 7)
DECLARE @fecha DATE, @hora TIME;
SELECT @fecha = CITA.fecha_cita, @hora = CITA.hora_cita FROM CITA WHERE CITA.folio_cita = 12;
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, costo, linea_pago)
VALUES (3, 7, @fecha, @hora, 750, 'LPPRUEBA0007');
GO

--CITA: el paciente 1 ya tiene una cita pendiente con el doctor 7 (cita 12)
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, costo, linea_pago)
VALUES (1, 7, DATEADD(DAY, 20, CAST(GETDATE() AS DATE)), '10:00', 750, 'LPPRUEBA0008');
GO

--CITA: costo que no es el de la especialidad
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, costo, linea_pago)
VALUES (2, 3, DATEADD(DAY, 5, CAST(GETDATE() AS DATE)), '10:00', 500, 'LPPRUEBA0009');
GO

--CITA: reagendar (cambiar la fecha de la cita 12)
UPDATE CITA SET fecha_cita = DATEADD(DAY, 1, fecha_cita) WHERE folio_cita = 12;
GO

--CITA: cambiar el estatus de una cita que ya termino (la cita 1 esta atendida)
UPDATE CITA SET estatus = 'Pagada pendiente por atender' WHERE folio_cita = 1;
GO

--CITA: marcar No acudio antes de que pase el dia de la cita
UPDATE CITA SET estatus = 'No acudio' WHERE folio_cita = 12;
GO

--CITA: marcar atendida sin receta
UPDATE CITA SET estatus = 'Atendida' WHERE folio_cita = 12;
GO

--CITA: cancelar cambiando el estatus sin registrar la cancelacion
UPDATE CITA SET estatus = 'Cancelada paciente' WHERE folio_cita = 12;
GO

--CITA: borrar una cita
DELETE FROM CITA WHERE folio_cita = 25;
GO

--PAGO_CITA: pagar una cita que ya se cancelo por falta de pago (cita 24)
INSERT INTO PAGO_CITA (folio_cita, monto, metodo_pago) VALUES (24, 750, 'Tarjeta');
GO

--PAGO_CITA: pagar con un monto diferente al costo
DECLARE @folio INT;
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, costo, linea_pago)
VALUES (2, 3, DATEADD(DAY, 5, CAST(GETDATE() AS DATE)), '10:00', 900, 'LPPRUEBA0010');
SET @folio = SCOPE_IDENTITY();
INSERT INTO PAGO_CITA (folio_cita, monto, metodo_pago) VALUES (@folio, 500, 'Efectivo');
GO

--PAGO_CITA: pagar despues de las 8 horas
DECLARE @folio INT;
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, costo, linea_pago)
VALUES (2, 3, DATEADD(DAY, 5, CAST(GETDATE() AS DATE)), '10:00', 900, 'LPPRUEBA0011');
SET @folio = SCOPE_IDENTITY();
INSERT INTO PAGO_CITA (folio_cita, monto, fecha_pago, metodo_pago) VALUES (@folio, 900, DATEADD(HOUR, 9, GETDATE()), 'Efectivo');
GO

--CANCELACION: cancelar una cita que ya fue atendida (cita 1)
INSERT INTO CANCELACION (folio_cita, solicitada_por, motivo) VALUES (1, 'Paciente', 'Prueba');
GO

--CANCELACION: la del doctor se registra directo como Aprobada
INSERT INTO CANCELACION (folio_cita, solicitada_por, motivo, estado) VALUES (12, 'Doctor', 'Prueba', 'Aprobada');
GO

--CANCELACION: el sistema cancela una cita que todavia esta dentro de sus 8 horas
DECLARE @folio INT;
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, costo, linea_pago)
VALUES (2, 3, DATEADD(DAY, 5, CAST(GETDATE() AS DATE)), '10:00', 900, 'LPPRUEBA0012');
SET @folio = SCOPE_IDENTITY();
INSERT INTO CANCELACION (folio_cita, solicitada_por, motivo) VALUES (@folio, 'Sistema', 'No se pago en 8 horas');
GO

--CANCELACION: la cita 13 ya tiene una cancelacion pendiente
INSERT INTO CANCELACION (folio_cita, solicitada_por, motivo, estado) VALUES (13, 'Doctor', 'Prueba', 'Pendiente');
GO

--CANCELACION: la cancelacion pendiente de la cita 13 la intenta aprobar un doctor (num_empleado 3)
UPDATE CANCELACION SET estado = 'Aprobada', aprobada_por = 3 WHERE folio_cita = 13 AND estado = 'Pendiente';
GO

--CANCELACION: volver a resolver una cancelacion que ya se resolvio (la de la cita 14 fue rechazada)
UPDATE CANCELACION SET estado = 'Aprobada', aprobada_por = 1 WHERE folio_cita = 14;
GO

--HISTORIAL_MEDICO: el paciente 3 no tiene cita pagada hoy
INSERT INTO HISTORIAL_MEDICO (id_paciente, peso, estatura, presion, temperatura, alergias)
VALUES (3, 70, 1.70, '120/80', 36.5, 'Ninguna');
GO

--RECETA: la cita 12 esta pagada pero no es de hoy
INSERT INTO RECETA (folio_cita, diagnostico, tratamiento) VALUES (12, 'Prueba', 'Prueba');
GO

--RECETA: la cita 17 esta cancelada
INSERT INTO RECETA (folio_cita, diagnostico, tratamiento) VALUES (17, 'Prueba', 'Prueba');
GO

--PAGO_MEDICAMENTO: no hay piezas suficientes (Tamoxifeno tiene 30)
DECLARE @ticket INT;
INSERT INTO TICKET (num_empleado, nombre_cliente, metodo_pago) VALUES (2, 'Cliente de prueba', 'Efectivo');
SET @ticket = SCOPE_IDENTITY();
INSERT INTO PAGO_MEDICAMENTO (id_ticket, id_medicamento, cantidad, precio_unitario) VALUES (@ticket, 15, 500, 450);
GO

--BITACORA: modificar un registro
UPDATE BITACORA_HISTORIAL_CITA SET usuario = 'otro' WHERE id_historial = 1;
GO

--BITACORA: borrar un registro
DELETE FROM BITACORA_HISTORIAL_CITA WHERE id_historial = 1;
GO

--TICKET_CITA: borrar un ticket de cita
DELETE FROM TICKET_CITA WHERE folio_ticket = 1;
GO

--PARTE 2: CASOS QUE DEBEN FUNCIONAR

--Escenario 1: agendar, pagar y cancelar con 48 h o mas (se devuelve el 100%)
BEGIN TRAN;
DECLARE @folio INT;
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, costo, linea_pago)
VALUES (2, 3, DATEADD(DAY, 5, CAST(GETDATE() AS DATE)), '10:00', 900, 'LPPRUEBA0101');
SET @folio = SCOPE_IDENTITY();
INSERT INTO PAGO_CITA (folio_cita, monto, metodo_pago) VALUES (@folio, 900, 'Tarjeta');
INSERT INTO CANCELACION (folio_cita, solicitada_por, motivo) VALUES (@folio, 'Paciente', 'Prueba 48 h');
--Esperado: cita Cancelada paciente, devolucion 100% (900), ticket con total 0 y 3 movimientos en la bitacora
SELECT * FROM CITA WHERE folio_cita = @folio;
SELECT * FROM CANCELACION WHERE folio_cita = @folio;
SELECT * FROM TICKET_CITA WHERE folio_cita = @folio;
SELECT * FROM BITACORA_HISTORIAL_CITA WHERE folio_cita = @folio ORDER BY id_historial;
ROLLBACK TRAN;
GO

--Escenario 2: agendar y cancelar sin pagar (se devuelve 0%)
BEGIN TRAN;
DECLARE @folio INT;
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, costo, linea_pago)
VALUES (2, 3, DATEADD(DAY, 5, CAST(GETDATE() AS DATE)), '10:00', 900, 'LPPRUEBA0102');
SET @folio = SCOPE_IDENTITY();
INSERT INTO CANCELACION (folio_cita, solicitada_por, motivo) VALUES (@folio, 'Paciente', 'Prueba sin pago');
--Esperado: cita Cancelada paciente, aplica_politica 0, devolucion 0 y en la bitacora 'Sin pago: 0%'
SELECT * FROM CANCELACION WHERE folio_cita = @folio;
SELECT * FROM BITACORA_HISTORIAL_CITA WHERE folio_cita = @folio ORDER BY id_historial;
ROLLBACK TRAN;
GO

--Escenario 3: el sistema cancela una cita que no se pago en 8 horas
BEGIN TRAN;
DECLARE @folio INT;
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, fecha_registro, costo, linea_pago)
VALUES (2, 3, DATEADD(DAY, 5, CAST(GETDATE() AS DATE)), '10:00', DATEADD(HOUR, -9, GETDATE()), 900, 'LPPRUEBA0103');
SET @folio = SCOPE_IDENTITY();
INSERT INTO CANCELACION (folio_cita, solicitada_por, motivo) VALUES (@folio, 'Sistema', 'No se pago en 8 horas');
--Esperado: cita Cancelada falta de pago y en la bitacora 'Falta de pago: 0%'
SELECT * FROM CITA WHERE folio_cita = @folio;
SELECT * FROM BITACORA_HISTORIAL_CITA WHERE folio_cita = @folio ORDER BY id_historial;
ROLLBACK TRAN;
GO

--Escenario 4: el doctor pide cancelar la cita 12 y la recepcionista (num_empleado 1) la aprueba
BEGIN TRAN;
INSERT INTO CANCELACION (folio_cita, solicitada_por, motivo, estado) VALUES (12, 'Doctor', 'Prueba doctor', 'Pendiente');
--Esperado: la cita sigue pagada mientras esta pendiente
SELECT folio_cita, estatus FROM CITA WHERE folio_cita = 12;
UPDATE CANCELACION SET estado = 'Aprobada', aprobada_por = 1 WHERE folio_cita = 12 AND estado = 'Pendiente';
--Esperado: cita Cancelada doctor, devolucion 100% (750) y ticket con total 0
SELECT * FROM V_CANCELACIONES WHERE folio_cita = 12;
SELECT * FROM TICKET_CITA WHERE folio_cita = 12;
SELECT * FROM V_BITACORA_CITAS WHERE folio_cita = 12 ORDER BY id_historial;
ROLLBACK TRAN;
GO

--Escenario 5: la recepcionista rechaza la cancelacion pendiente de la cita 13
BEGIN TRAN;
UPDATE CANCELACION SET estado = 'Rechazada', aprobada_por = 1 WHERE folio_cita = 13 AND estado = 'Pendiente';
--Esperado: cancelacion Rechazada y la cita sigue Pagada pendiente por atender
SELECT * FROM V_CANCELACIONES WHERE folio_cita = 13;
SELECT folio_cita, estatus FROM CITA WHERE folio_cita = 13;
ROLLBACK TRAN;
GO

--Escenario 6: cita de hoy pagada, historial, receta y queda atendida
--Solo para la prueba se apaga TR_CITA_AGENDAR, porque la regla de 48 h no deja agendar para hoy
BEGIN TRAN;
DECLARE @folio INT;
DISABLE TRIGGER TR_CITA_AGENDAR ON CITA;
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, costo, linea_pago)
VALUES (2, 3, CAST(GETDATE() AS DATE), '07:00', 900, 'LPPRUEBA0106');
SET @folio = SCOPE_IDENTITY();
ENABLE TRIGGER TR_CITA_AGENDAR ON CITA;
INSERT INTO PAGO_CITA (folio_cita, monto, metodo_pago) VALUES (@folio, 900, 'Efectivo');
INSERT INTO HISTORIAL_MEDICO (id_paciente, peso, estatura, presion, temperatura, alergias, padecimientos_previos, observaciones)
VALUES (2, 72.5, 1.68, '120/80', 36.5, 'Ninguna', 'Ninguno', 'Prueba del trigger');
INSERT INTO RECETA (folio_cita, diagnostico, tratamiento, observaciones) VALUES (@folio, 'Revision general', 'Reposo', 'Prueba');
INSERT INTO RECETA_MEDICAMENTO (folio_receta, medicamento, dosis, duracion) VALUES (SCOPE_IDENTITY(), 'Paracetamol 500 mg', '1 tableta cada 8 horas', '3 dias');
--Esperado: cita Atendida y en la bitacora el ultimo movimiento con el folio de la receta
SELECT folio_cita, estatus FROM CITA WHERE folio_cita = @folio;
SELECT * FROM V_RECETA WHERE folio_cita = @folio;
SELECT * FROM BITACORA_HISTORIAL_CITA WHERE folio_cita = @folio ORDER BY id_historial;
ROLLBACK TRAN;
GO

--Escenario 7: cita de ayer pagada y el paciente no llego (No acudio)
BEGIN TRAN;
DECLARE @folio INT;
DISABLE TRIGGER TR_CITA_AGENDAR ON CITA;
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, fecha_registro, costo, linea_pago)
VALUES (2, 3, DATEADD(DAY, -1, CAST(GETDATE() AS DATE)), '07:00', DATEADD(DAY, -3, GETDATE()), 900, 'LPPRUEBA0107');
SET @folio = SCOPE_IDENTITY();
ENABLE TRIGGER TR_CITA_AGENDAR ON CITA;
INSERT INTO PAGO_CITA (folio_cita, monto, fecha_pago, metodo_pago) VALUES (@folio, 900, DATEADD(HOUR, 1, DATEADD(DAY, -3, GETDATE())), 'Tarjeta');
UPDATE CITA SET estatus = 'No acudio' WHERE folio_cita = @folio;
--Esperado: cita No acudio y en la bitacora de Pagada a No acudio
SELECT * FROM BITACORA_HISTORIAL_CITA WHERE folio_cita = @folio ORDER BY id_historial;
ROLLBACK TRAN;
GO

--Escenario 8: venta de servicios y medicamentos a publico en general y devolucion
BEGIN TRAN;
DECLARE @ticket INT;
INSERT INTO TICKET (num_empleado, nombre_cliente, metodo_pago) VALUES (2, 'Cliente de prueba', 'Efectivo');
SET @ticket = SCOPE_IDENTITY();
--Se manda precio 1, el trigger pone el precio del catalogo
INSERT INTO PAGO_SERVICIO (id_ticket, id_servicio, cantidad, precio_unitario) VALUES (@ticket, 1, 1, 1);
INSERT INTO PAGO_MEDICAMENTO (id_ticket, id_medicamento, cantidad, precio_unitario) VALUES (@ticket, 1, 2, 1);
--Esperado: Inyeccion 80 y 2 Paracetamol de 45, subtotales 80 y 90, total 170; stock de Paracetamol baja 2 piezas
SELECT * FROM V_TICKET_DETALLE WHERE id_ticket = @ticket;
SELECT * FROM TICKET WHERE id_ticket = @ticket;
SELECT nombre, stock FROM MEDICAMENTO WHERE id_medicamento = 1;
--Devolucion del Paracetamol
DELETE FROM PAGO_MEDICAMENTO WHERE id_ticket = @ticket AND id_medicamento = 1;
--Esperado: el stock regresa y el ticket queda en 80
SELECT * FROM TICKET WHERE id_ticket = @ticket;
SELECT nombre, stock FROM MEDICAMENTO WHERE id_medicamento = 1;
ROLLBACK TRAN;
GO
