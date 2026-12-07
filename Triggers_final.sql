--Proyecto final Bases de Datos: SGBD Hospital
--Script 05: triggers (se corre despues de las vistas)
--Los datos de prueba ya estan cargados, los triggers solo revisan lo nuevo

USE HospitalDB;
GO

--Al agendar una cita valida las reglas de la agenda y la guarda en la bitacora
CREATE TRIGGER TR_CITA_AGENDAR
ON CITA
AFTER INSERT
AS
BEGIN
SET NOCOUNT ON;

--La cita nace pendiente de pago
IF EXISTS (SELECT 1 FROM inserted WHERE inserted.estatus <> 'Agendada pendiente de pago')
BEGIN
RAISERROR('La cita se agenda como pendiente de pago', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--No se agenda en fecha pasada
IF EXISTS (SELECT 1 FROM inserted WHERE CAST(inserted.fecha_cita AS DATETIME) + CAST(inserted.hora_cita AS DATETIME) <= GETDATE())
BEGIN
RAISERROR('No se puede agendar una cita en una fecha u hora pasada', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--Minimo 48 horas antes
IF EXISTS (SELECT 1 FROM inserted WHERE CAST(inserted.fecha_cita AS DATETIME) + CAST(inserted.hora_cita AS DATETIME) < DATEADD(HOUR, 48, GETDATE()))
BEGIN
RAISERROR('La cita se agenda con minimo 48 horas de anticipacion', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--Maximo 3 meses despues
IF EXISTS (SELECT 1 FROM inserted WHERE inserted.fecha_cita > DATEADD(MONTH, 3, CAST(GETDATE() AS DATE)))
BEGIN
RAISERROR('La cita se agenda maximo con 3 meses de anticipacion', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--El paciente debe estar activo
IF EXISTS (SELECT 1 FROM inserted
JOIN PACIENTE ON PACIENTE.id_paciente = inserted.id_paciente
JOIN USUARIO ON USUARIO.id_usuario = PACIENTE.id_usuario
WHERE USUARIO.activo = 0)
BEGIN
RAISERROR('El paciente esta dado de baja', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--El doctor debe estar activo
IF EXISTS (SELECT 1 FROM inserted
JOIN EMPLEADO ON EMPLEADO.num_empleado = inserted.num_empleado_doctor
JOIN USUARIO ON USUARIO.id_usuario = EMPLEADO.id_usuario
WHERE USUARIO.activo = 0)
BEGIN
RAISERROR('El doctor esta dado de baja', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--Dentro del horario del doctor (la consulta dura 30 minutos)
IF EXISTS (SELECT 1 FROM inserted
JOIN DOCTOR ON DOCTOR.num_empleado = inserted.num_empleado_doctor
WHERE inserted.hora_cita < DOCTOR.hora_entrada OR DATEADD(MINUTE, 30, inserted.hora_cita) > DOCTOR.hora_salida)
BEGIN
RAISERROR('La hora esta fuera del horario del doctor', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--El doctor no debe tener otra cita a esa hora
IF EXISTS (SELECT 1 FROM inserted
JOIN CITA ON CITA.num_empleado_doctor = inserted.num_empleado_doctor
AND CITA.fecha_cita = inserted.fecha_cita
AND CITA.hora_cita = inserted.hora_cita
AND CITA.folio_cita <> inserted.folio_cita
WHERE CITA.estatus IN ('Agendada pendiente de pago', 'Pagada pendiente por atender'))
BEGIN
RAISERROR('El doctor ya tiene una cita en esa fecha y hora', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--El paciente no debe tener otra cita pendiente con el mismo doctor
IF EXISTS (SELECT 1 FROM inserted
JOIN CITA ON CITA.id_paciente = inserted.id_paciente
AND CITA.num_empleado_doctor = inserted.num_empleado_doctor
AND CITA.folio_cita <> inserted.folio_cita
WHERE CITA.estatus IN ('Agendada pendiente de pago', 'Pagada pendiente por atender'))
BEGIN
RAISERROR('El paciente ya tiene una cita pendiente con este doctor', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--El costo debe ser el de la especialidad del doctor
IF EXISTS (SELECT 1 FROM inserted
JOIN DOCTOR ON DOCTOR.num_empleado = inserted.num_empleado_doctor
JOIN ESPECIALIDAD ON ESPECIALIDAD.id_especialidad = DOCTOR.id_especialidad
WHERE inserted.costo <> ESPECIALIDAD.costo_consulta)
BEGIN
RAISERROR('El costo no corresponde a la especialidad del doctor', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--Bitacora: primer movimiento de la cita
INSERT INTO BITACORA_HISTORIAL_CITA (usuario, maquina_ip, folio_cita, fecha_cita, hora_cita, id_paciente, id_doctor,
id_especialidad, especialidad, consultorio, estatus_anterior, estatus_cita, costo)
SELECT SUSER_SNAME(), HOST_NAME(), inserted.folio_cita, inserted.fecha_cita, inserted.hora_cita, inserted.id_paciente,
inserted.num_empleado_doctor, ESPECIALIDAD.id_especialidad, ESPECIALIDAD.nombre, CONSULTORIO.numero, NULL, inserted.estatus, inserted.costo
FROM inserted
JOIN DOCTOR ON DOCTOR.num_empleado = inserted.num_empleado_doctor
JOIN ESPECIALIDAD ON ESPECIALIDAD.id_especialidad = DOCTOR.id_especialidad
JOIN CONSULTORIO ON CONSULTORIO.id_consultorio = DOCTOR.id_consultorio;
END
GO

--Al cambiar una cita: no se reagenda, valida el cambio de estatus y lo guarda en la bitacora
CREATE TRIGGER TR_CITA_ESTATUS
ON CITA
AFTER UPDATE
AS
BEGIN
SET NOCOUNT ON;

--No se reagenda: no cambia paciente, doctor, fecha, hora, costo ni linea de pago
IF EXISTS (SELECT 1 FROM inserted
JOIN deleted ON deleted.folio_cita = inserted.folio_cita
WHERE inserted.id_paciente <> deleted.id_paciente
OR inserted.num_empleado_doctor <> deleted.num_empleado_doctor
OR inserted.fecha_cita <> deleted.fecha_cita
OR inserted.hora_cita <> deleted.hora_cita
OR inserted.costo <> deleted.costo
OR inserted.linea_pago <> deleted.linea_pago)
BEGIN
RAISERROR('No se permite reagendar ni modificar los datos de la cita, solo cancelarla', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--Una cita que ya termino no cambia de estatus
IF EXISTS (SELECT 1 FROM inserted
JOIN deleted ON deleted.folio_cita = inserted.folio_cita
WHERE inserted.estatus <> deleted.estatus
AND deleted.estatus NOT IN ('Agendada pendiente de pago', 'Pagada pendiente por atender'))
BEGIN
RAISERROR('La cita ya termino y su estatus no se puede cambiar', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--No se regresa a pendiente de pago
IF EXISTS (SELECT 1 FROM inserted
JOIN deleted ON deleted.folio_cita = inserted.folio_cita
WHERE inserted.estatus <> deleted.estatus AND inserted.estatus = 'Agendada pendiente de pago')
BEGIN
RAISERROR('La cita no puede regresar a pendiente de pago', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--Pagada: debe existir el pago
IF EXISTS (SELECT 1 FROM inserted
JOIN deleted ON deleted.folio_cita = inserted.folio_cita
WHERE inserted.estatus <> deleted.estatus AND inserted.estatus = 'Pagada pendiente por atender'
AND NOT EXISTS (SELECT 1 FROM PAGO_CITA WHERE PAGO_CITA.folio_cita = inserted.folio_cita))
BEGIN
RAISERROR('La cita no tiene pago registrado', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--Atendida: debe existir la receta
IF EXISTS (SELECT 1 FROM inserted
JOIN deleted ON deleted.folio_cita = inserted.folio_cita
WHERE inserted.estatus <> deleted.estatus AND inserted.estatus = 'Atendida'
AND NOT EXISTS (SELECT 1 FROM RECETA WHERE RECETA.folio_cita = inserted.folio_cita))
BEGIN
RAISERROR('La cita se marca atendida cuando el doctor genera la receta', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--No acudio: solo si estaba pagada y ya paso el dia de la cita
IF EXISTS (SELECT 1 FROM inserted
JOIN deleted ON deleted.folio_cita = inserted.folio_cita
WHERE inserted.estatus <> deleted.estatus AND inserted.estatus = 'No acudio'
AND (deleted.estatus <> 'Pagada pendiente por atender'
OR inserted.fecha_cita >= CAST(GETDATE() AS DATE)))
BEGIN
RAISERROR('Solo se marca No acudio en una cita pagada y cuando ya paso el dia de la cita', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--Cancelada: debe existir una cancelacion aprobada
IF EXISTS (SELECT 1 FROM inserted
JOIN deleted ON deleted.folio_cita = inserted.folio_cita
WHERE inserted.estatus <> deleted.estatus AND inserted.estatus LIKE 'Cancelada%'
AND NOT EXISTS (SELECT 1 FROM CANCELACION WHERE CANCELACION.folio_cita = inserted.folio_cita AND CANCELACION.estado = 'Aprobada'))
BEGIN
RAISERROR('Para cancelar la cita se registra una cancelacion', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--Bitacora: un registro por cada cambio de estatus (con receta y politica de cancelacion si aplican)
INSERT INTO BITACORA_HISTORIAL_CITA (usuario, maquina_ip, folio_cita, fecha_cita, hora_cita, id_paciente, id_doctor,
id_especialidad, especialidad, consultorio, estatus_anterior, estatus_cita, costo, folio_receta, politica_cancela, monto_devuelto)
SELECT SUSER_SNAME(), HOST_NAME(), inserted.folio_cita, inserted.fecha_cita, inserted.hora_cita, inserted.id_paciente,
inserted.num_empleado_doctor, ESPECIALIDAD.id_especialidad, ESPECIALIDAD.nombre, CONSULTORIO.numero,
deleted.estatus, inserted.estatus, inserted.costo, RECETA.folio_receta,
CASE
WHEN CANCELACION.id_cancelacion IS NULL THEN NULL
WHEN CANCELACION.solicitada_por = 'Doctor' THEN 'Cancelacion por doctor: 100%'
WHEN CANCELACION.solicitada_por = 'Sistema' THEN 'Falta de pago: 0%'
WHEN CANCELACION.aplica_politica = 0 THEN 'Sin pago: 0%'
WHEN CANCELACION.porcentaje_devolucion = 100 THEN '48 h o mas: 100%'
WHEN CANCELACION.porcentaje_devolucion = 50 THEN 'Entre 24 y 48 h: 50%'
ELSE 'Menos de 24 h: 0%'
END,
CANCELACION.monto_devuelto
FROM inserted
JOIN deleted ON deleted.folio_cita = inserted.folio_cita
JOIN DOCTOR ON DOCTOR.num_empleado = inserted.num_empleado_doctor
JOIN ESPECIALIDAD ON ESPECIALIDAD.id_especialidad = DOCTOR.id_especialidad
JOIN CONSULTORIO ON CONSULTORIO.id_consultorio = DOCTOR.id_consultorio
LEFT JOIN RECETA ON RECETA.folio_cita = inserted.folio_cita
LEFT JOIN CANCELACION ON CANCELACION.folio_cita = inserted.folio_cita AND CANCELACION.estado = 'Aprobada'
WHERE inserted.estatus <> deleted.estatus;
END
GO

--Las citas no se borran, se cancelan
CREATE TRIGGER TR_CITA_NO_BORRAR
ON CITA
INSTEAD OF DELETE
AS
BEGIN
RAISERROR('Las citas no se borran, se cancelan', 16, 1);
ROLLBACK TRANSACTION;
END
GO

--Al pagar una cita: valida el pago, la pone como pagada y genera su ticket
CREATE TRIGGER TR_PAGO_CITA
ON PAGO_CITA
AFTER INSERT
AS
BEGIN
SET NOCOUNT ON;

--Solo se paga una cita pendiente de pago
IF EXISTS (SELECT 1 FROM inserted
JOIN CITA ON CITA.folio_cita = inserted.folio_cita
WHERE CITA.estatus <> 'Agendada pendiente de pago')
BEGIN
RAISERROR('La cita no esta pendiente de pago', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--Se paga dentro de las 8 horas
IF EXISTS (SELECT 1 FROM inserted
JOIN CITA ON CITA.folio_cita = inserted.folio_cita
WHERE inserted.fecha_pago > DATEADD(HOUR, 8, CITA.fecha_registro))
BEGIN
RAISERROR('Ya pasaron las 8 horas para pagar la cita', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--Se paga el costo exacto
IF EXISTS (SELECT 1 FROM inserted
JOIN CITA ON CITA.folio_cita = inserted.folio_cita
WHERE inserted.monto <> CITA.costo)
BEGIN
RAISERROR('El monto no es igual al costo de la cita', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--La cita pasa a pagada (esto dispara TR_CITA_ESTATUS y se guarda en la bitacora)
UPDATE CITA
SET estatus = 'Pagada pendiente por atender'
FROM CITA
JOIN inserted ON inserted.folio_cita = CITA.folio_cita;

--Ticket de la cita
INSERT INTO TICKET_CITA (fecha, folio_cita, paciente, doctor, especialidad, consultorio, fecha_cita, hora_cita,
metodo_pago, usuario, subtotal, monto_devuelto, total)
SELECT inserted.fecha_pago, CITA.folio_cita,
PACIENTE.nombre + ' ' + PACIENTE.ap_paterno + ' ' + ISNULL(PACIENTE.ap_materno, ''),
EMPLEADO.nombre + ' ' + EMPLEADO.ap_paterno + ' ' + ISNULL(EMPLEADO.ap_materno, ''),
ESPECIALIDAD.nombre, CONSULTORIO.numero, CITA.fecha_cita, CITA.hora_cita,
inserted.metodo_pago, SUSER_SNAME(), dbo.fn_SubtotalCita(CITA.folio_cita), 0, dbo.fn_TotalCita(CITA.folio_cita)
FROM inserted
JOIN CITA ON CITA.folio_cita = inserted.folio_cita
JOIN PACIENTE ON PACIENTE.id_paciente = CITA.id_paciente
JOIN DOCTOR ON DOCTOR.num_empleado = CITA.num_empleado_doctor
JOIN EMPLEADO ON EMPLEADO.num_empleado = DOCTOR.num_empleado
JOIN ESPECIALIDAD ON ESPECIALIDAD.id_especialidad = DOCTOR.id_especialidad
JOIN CONSULTORIO ON CONSULTORIO.id_consultorio = DOCTOR.id_consultorio;
END
GO

--Al registrar o resolver una cancelacion: valida, calcula la devolucion, actualiza el ticket y cancela la cita
--Paciente y Sistema se registran Aprobada; la del Doctor se registra Pendiente y la recepcionista la aprueba o rechaza
CREATE TRIGGER TR_CANCELACION
ON CANCELACION
AFTER INSERT, UPDATE
AS
BEGIN
SET NOCOUNT ON;

--La cita debe estar pendiente y su hora no debe haber pasado (la funcion regresa NULL)
IF EXISTS (SELECT 1 FROM inserted
WHERE inserted.estado <> 'Rechazada'
AND dbo.fn_PorcentajeReembolso(inserted.folio_cita, inserted.solicitada_por) IS NULL)
BEGIN
RAISERROR('La cita ya termino o ya paso su hora, no se puede cancelar', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--Validaciones cuando se registra la cancelacion
IF NOT EXISTS (SELECT 1 FROM deleted)
BEGIN

--La cita no debe tener otra cancelacion pendiente o aprobada
IF EXISTS (SELECT 1 FROM inserted
JOIN CANCELACION ON CANCELACION.folio_cita = inserted.folio_cita
AND CANCELACION.id_cancelacion <> inserted.id_cancelacion
WHERE CANCELACION.estado IN ('Pendiente', 'Aprobada'))
BEGIN
RAISERROR('La cita ya tiene una cancelacion en proceso', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--La del doctor empieza Pendiente; la del paciente y la del sistema empiezan Aprobada
IF EXISTS (SELECT 1 FROM inserted
WHERE (inserted.solicitada_por = 'Doctor' AND inserted.estado <> 'Pendiente')
OR (inserted.solicitada_por IN ('Paciente', 'Sistema') AND inserted.estado <> 'Aprobada'))
BEGIN
RAISERROR('La cancelacion del doctor se registra Pendiente; la del paciente y la del sistema, Aprobada', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--El sistema solo cancela citas sin pagar despues de 8 horas
IF EXISTS (SELECT 1 FROM inserted
JOIN CITA ON CITA.folio_cita = inserted.folio_cita
WHERE inserted.solicitada_por = 'Sistema'
AND (CITA.estatus <> 'Agendada pendiente de pago' OR DATEADD(HOUR, 8, CITA.fecha_registro) > GETDATE()))
BEGIN
RAISERROR('El sistema solo cancela citas sin pagar despues de 8 horas', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

END

--Validaciones cuando la recepcionista resuelve la cancelacion del doctor
IF EXISTS (SELECT 1 FROM deleted)
BEGIN

--Solo se resuelve una cancelacion pendiente
IF EXISTS (SELECT 1 FROM inserted
JOIN deleted ON deleted.id_cancelacion = inserted.id_cancelacion
WHERE deleted.estado <> 'Pendiente')
BEGIN
RAISERROR('La cancelacion ya fue resuelta', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--La resuelve una recepcionista
IF EXISTS (SELECT 1 FROM inserted
WHERE inserted.estado IN ('Aprobada', 'Rechazada')
AND NOT EXISTS (SELECT 1 FROM EMPLEADO
JOIN USUARIO ON USUARIO.id_usuario = EMPLEADO.id_usuario
WHERE EMPLEADO.num_empleado = inserted.aprobada_por AND USUARIO.rol = 'Recepcionista'))
BEGIN
RAISERROR('La cancelacion del doctor la resuelve una recepcionista', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

END

--Calcula si aplica la politica, el porcentaje y el monto que se devuelve
--(con la opcion RECURSIVE_TRIGGERS apagada, que es lo normal, este UPDATE no vuelve a disparar el trigger)
UPDATE CANCELACION
SET aplica_politica = CASE WHEN inserted.solicitada_por = 'Paciente' AND EXISTS (SELECT 1 FROM PAGO_CITA WHERE PAGO_CITA.folio_cita = inserted.folio_cita) THEN 1 ELSE 0 END,
porcentaje_devolucion = dbo.fn_PorcentajeReembolso(inserted.folio_cita, inserted.solicitada_por),
monto_devuelto = dbo.fn_MontoReembolso(inserted.folio_cita, inserted.solicitada_por)
FROM CANCELACION
JOIN inserted ON inserted.id_cancelacion = CANCELACION.id_cancelacion
WHERE inserted.estado = 'Aprobada';

--Ticket de la cita: se descuenta lo devuelto
UPDATE TICKET_CITA
SET monto_devuelto = CANCELACION.monto_devuelto,
total = TICKET_CITA.subtotal - CANCELACION.monto_devuelto
FROM TICKET_CITA
JOIN inserted ON inserted.folio_cita = TICKET_CITA.folio_cita
JOIN CANCELACION ON CANCELACION.id_cancelacion = inserted.id_cancelacion
WHERE inserted.estado = 'Aprobada';

--La cita se cancela (esto dispara TR_CITA_ESTATUS y se guarda en la bitacora con la politica)
UPDATE CITA
SET estatus = CASE inserted.solicitada_por
WHEN 'Paciente' THEN 'Cancelada paciente'
WHEN 'Doctor' THEN 'Cancelada doctor'
ELSE 'Cancelada falta de pago'
END
FROM CITA
JOIN inserted ON inserted.folio_cita = CITA.folio_cita
WHERE inserted.estado = 'Aprobada';
END
GO

--Al registrar el historial medico: el paciente debe tener una cita pagada ese dia
CREATE TRIGGER TR_HISTORIAL_MEDICO
ON HISTORIAL_MEDICO
AFTER INSERT
AS
BEGIN
SET NOCOUNT ON;
IF EXISTS (SELECT 1 FROM inserted
WHERE NOT EXISTS (SELECT 1 FROM CITA
WHERE CITA.id_paciente = inserted.id_paciente
AND CITA.fecha_cita = CAST(inserted.fecha AS DATE)
AND CITA.estatus = 'Pagada pendiente por atender'))
BEGIN
RAISERROR('El historial se registra cuando el paciente llega a su cita pagada del dia', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END
END
GO

--Al generar la receta: valida la cita y el historial del dia y marca la cita como atendida
CREATE TRIGGER TR_RECETA
ON RECETA
AFTER INSERT
AS
BEGIN
SET NOCOUNT ON;

--La cita debe estar pagada
IF EXISTS (SELECT 1 FROM inserted
JOIN CITA ON CITA.folio_cita = inserted.folio_cita
WHERE CITA.estatus <> 'Pagada pendiente por atender')
BEGIN
RAISERROR('Solo se genera receta de una cita pagada pendiente por atender', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--La receta se hace el mismo dia de la cita
IF EXISTS (SELECT 1 FROM inserted
JOIN CITA ON CITA.folio_cita = inserted.folio_cita
WHERE CITA.fecha_cita <> CAST(inserted.fecha AS DATE))
BEGIN
RAISERROR('La receta se genera el dia de la cita', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--Primero se registra el historial medico del dia
IF EXISTS (SELECT 1 FROM inserted
JOIN CITA ON CITA.folio_cita = inserted.folio_cita
WHERE NOT EXISTS (SELECT 1 FROM HISTORIAL_MEDICO
WHERE HISTORIAL_MEDICO.id_paciente = CITA.id_paciente
AND CAST(HISTORIAL_MEDICO.fecha AS DATE) = CITA.fecha_cita))
BEGIN
RAISERROR('Primero se registra el historial medico del paciente', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--La cita pasa a atendida (esto dispara TR_CITA_ESTATUS y se guarda en la bitacora con el folio de la receta)
UPDATE CITA
SET estatus = 'Atendida'
FROM CITA
JOIN inserted ON inserted.folio_cita = CITA.folio_cita;
END
GO

--Al cobrar servicios: pone el precio del catalogo y recalcula el ticket
CREATE TRIGGER TR_PAGO_SERVICIO
ON PAGO_SERVICIO
AFTER INSERT, DELETE
AS
BEGIN
SET NOCOUNT ON;

--Precio del catalogo
UPDATE PAGO_SERVICIO
SET precio_unitario = SERVICIO.precio
FROM PAGO_SERVICIO
JOIN inserted ON inserted.id_ticket = PAGO_SERVICIO.id_ticket AND inserted.id_servicio = PAGO_SERVICIO.id_servicio
JOIN SERVICIO ON SERVICIO.id_servicio = PAGO_SERVICIO.id_servicio;

--Primero los subtotales y despues el total
UPDATE TICKET
SET subtotal_servicios = dbo.fn_SubtotalServicios(TICKET.id_ticket),
subtotal_medicamentos = dbo.fn_SubtotalMedicamentos(TICKET.id_ticket),
total = dbo.fn_TotalTicket(TICKET.id_ticket)
WHERE TICKET.id_ticket IN (SELECT inserted.id_ticket FROM inserted UNION SELECT deleted.id_ticket FROM deleted);
END
GO

--Al vender medicamentos: pone el precio del catalogo, valida y descuenta el stock y recalcula el ticket
CREATE TRIGGER TR_PAGO_MEDICAMENTO_VENTA
ON PAGO_MEDICAMENTO
AFTER INSERT
AS
BEGIN
SET NOCOUNT ON;

--Debe haber piezas suficientes
IF EXISTS (SELECT 1 FROM inserted
JOIN MEDICAMENTO ON MEDICAMENTO.id_medicamento = inserted.id_medicamento
WHERE MEDICAMENTO.stock < inserted.cantidad)
BEGIN
RAISERROR('No hay piezas suficientes del medicamento', 16, 1);
ROLLBACK TRANSACTION;
RETURN;
END

--Precio del catalogo
UPDATE PAGO_MEDICAMENTO
SET precio_unitario = MEDICAMENTO.precio
FROM PAGO_MEDICAMENTO
JOIN inserted ON inserted.id_ticket = PAGO_MEDICAMENTO.id_ticket AND inserted.id_medicamento = PAGO_MEDICAMENTO.id_medicamento
JOIN MEDICAMENTO ON MEDICAMENTO.id_medicamento = PAGO_MEDICAMENTO.id_medicamento;

--Descuenta el stock
UPDATE MEDICAMENTO
SET stock = MEDICAMENTO.stock - inserted.cantidad
FROM MEDICAMENTO
JOIN inserted ON inserted.id_medicamento = MEDICAMENTO.id_medicamento;

--Primero los subtotales y despues el total
UPDATE TICKET
SET subtotal_servicios = dbo.fn_SubtotalServicios(TICKET.id_ticket),
subtotal_medicamentos = dbo.fn_SubtotalMedicamentos(TICKET.id_ticket),
total = dbo.fn_TotalTicket(TICKET.id_ticket)
WHERE TICKET.id_ticket IN (SELECT inserted.id_ticket FROM inserted);
END
GO

--Devolucion de medicamentos: regresa las piezas al stock y recalcula el ticket
CREATE TRIGGER TR_PAGO_MEDICAMENTO_DEVOLUCION
ON PAGO_MEDICAMENTO
AFTER DELETE
AS
BEGIN
SET NOCOUNT ON;

--Regresa las piezas
UPDATE MEDICAMENTO
SET stock = MEDICAMENTO.stock + deleted.cantidad
FROM MEDICAMENTO
JOIN deleted ON deleted.id_medicamento = MEDICAMENTO.id_medicamento;

--Primero los subtotales y despues el total
UPDATE TICKET
SET subtotal_servicios = dbo.fn_SubtotalServicios(TICKET.id_ticket),
subtotal_medicamentos = dbo.fn_SubtotalMedicamentos(TICKET.id_ticket),
total = dbo.fn_TotalTicket(TICKET.id_ticket)
WHERE TICKET.id_ticket IN (SELECT deleted.id_ticket FROM deleted);
END
GO

--La bitacora solo se consulta e inserta: no se modifica ni se borra
CREATE TRIGGER TR_BITACORA_PROTEGER
ON BITACORA_HISTORIAL_CITA
INSTEAD OF UPDATE, DELETE
AS
BEGIN
RAISERROR('La bitacora no se puede modificar ni borrar', 16, 1);
ROLLBACK TRANSACTION;
END
GO

--El ticket de la cita no se borra (solo el trigger de cancelacion le descuenta la devolucion)
CREATE TRIGGER TR_TICKET_CITA_PROTEGER
ON TICKET_CITA
INSTEAD OF DELETE
AS
BEGIN
RAISERROR('El ticket de la cita no se puede borrar', 16, 1);
ROLLBACK TRANSACTION;
END
GO
