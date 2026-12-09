--Proyecto final Bases de Datos: SGBD Hospital
--Pruebas de la rubrica del 3er parcial (en el orden de la rubrica)
--Solo consultas: no cambian nada en la base
--Muestran todos los registros; los SP que piden un dato (nombre, cedula, id o ticket) llevan un ejemplo

USE HospitalDB;
GO

--1. CANCELAR CITA

--Todas las cancelaciones: quien la pidio, quien la resolvio, porcentaje y monto devuelto
SELECT * FROM V_CANCELACIONES ORDER BY folio_cita;

--Cuantas cancelaciones hay de cada tipo y cuanto se devolvio
SELECT solicitada_por, estado, porcentaje_devolucion, COUNT(*) AS cancelaciones, SUM(monto_devuelto) AS devuelto
FROM CANCELACION
GROUP BY solicitada_por, estado, porcentaje_devolucion
ORDER BY solicitada_por, porcentaje_devolucion;

--Todas las citas canceladas con lo pagado y lo devuelto
SELECT folio_cita, paciente, fecha_cita, hora_cita, especialidad, doctor, costo, monto_pagado, monto_devuelto, estatus
FROM V_CITAS_PACIENTE
WHERE estatus LIKE 'Cancelada%'
ORDER BY folio_cita;

--Todos los tickets de cita: lo pagado, lo devuelto y el total que se quedo el hospital
SELECT * FROM V_TICKETS_CITA ORDER BY folio_cita;

--Politica de cancelacion que guardo la bitacora en cada cita cancelada
SELECT folio_cita, fecha_mov, estatus_anterior, estatus_cita, politica_cancela, monto_devuelto
FROM BITACORA_HISTORIAL_CITA
WHERE estatus_cita LIKE 'Cancelada%'
ORDER BY folio_cita;

--2. ACTUALIZAR ESTATUS DE LA CITA

--Todas las citas con su estatus actual
SELECT * FROM V_CITAS_RECEPCION ORDER BY folio_cita;

--Cuantas citas hay en cada estatus
SELECT estatus, COUNT(*) AS citas
FROM CITA
GROUP BY estatus;

--Todos los pagos: de pendiente de pago a pendiente por atender
SELECT PAGO_CITA.folio_cita, PAGO_CITA.monto, PAGO_CITA.fecha_pago, PAGO_CITA.metodo_pago, CITA.estatus
FROM PAGO_CITA
JOIN CITA ON CITA.folio_cita = PAGO_CITA.folio_cita
ORDER BY PAGO_CITA.folio_cita;

--Todos los cambios a No acudio (transcurrido el dia de la cita)
SELECT * FROM V_BITACORA_CITAS
WHERE estatus_cita = 'No acudio'
ORDER BY folio_cita;

--3. ALTA Y BAJA DE UN DOCTOR

--Todos los doctores y si estan activos (la baja no borra: solo pone activo = 0)
SELECT num_empleado, doctor, especialidad, consultorio, username, activo
FROM V_DOCTORES
ORDER BY activo, doctor;

--Todos los usuarios dados de baja (siguen existiendo con su historial)
SELECT * FROM V_USUARIOS WHERE activo = 0;

--Doctores que tienen citas pendientes (a estos no se les puede dar de baja)
SELECT EMPLEADO.nombre + ' ' + EMPLEADO.ap_paterno AS doctor, COUNT(CITA.folio_cita) AS citas_pendientes
FROM CITA
JOIN EMPLEADO ON EMPLEADO.num_empleado = CITA.num_empleado_doctor
WHERE CITA.estatus IN ('Agendada pendiente de pago', 'Pagada pendiente por atender')
GROUP BY EMPLEADO.nombre, EMPLEADO.ap_paterno;

--4. CITAS DEL MEDICO (ATENDIDAS Y PENDIENTES POR ATENDER)

--Todas las citas atendidas y pendientes por atender de todos los medicos
SELECT CITA.folio_cita, CITA.fecha_cita, CITA.hora_cita, EMPLEADO.nombre + ' ' + EMPLEADO.ap_paterno AS doctor,
PACIENTE.nombre + ' ' + PACIENTE.ap_paterno AS paciente, CITA.estatus
FROM CITA
JOIN EMPLEADO ON EMPLEADO.num_empleado = CITA.num_empleado_doctor
JOIN PACIENTE ON PACIENTE.id_paciente = CITA.id_paciente
WHERE CITA.estatus IN ('Atendida', 'Pagada pendiente por atender')
ORDER BY doctor, CITA.fecha_cita;

--Pasando el nombre completo de un medico (lo que pide la rubrica)
EXEC sp_CitasMedico 'Alejandro García Ruiz';

--5. GENERAR RECETA

--Todas las recetas
SELECT * FROM V_RECETA ORDER BY folio_receta;

--Todos los medicamentos recetados (un registro por medicamento)
SELECT * FROM V_RECETA_MEDICAMENTOS ORDER BY folio_receta;

--Las citas con receta quedaron Atendidas
SELECT CITA.folio_cita, CITA.fecha_cita, CITA.estatus, RECETA.folio_receta
FROM CITA
JOIN RECETA ON RECETA.folio_cita = CITA.folio_cita
ORDER BY CITA.folio_cita;

--Todo el historial medico
SELECT * FROM V_HISTORIAL_MEDICO ORDER BY id_paciente, fecha;

--6. TICKET (TOTAL A PAGAR)

--Todos los tickets con sus subtotales y total
SELECT * FROM V_TICKETS ORDER BY id_ticket;

--Detalle de todos los tickets (servicios y medicamentos)
SELECT * FROM V_TICKET_DETALLE ORDER BY id_ticket, tipo;

--Emitir un ticket (ejemplo con el ticket 1): encabezado, detalle y totales con las funciones
EXEC sp_EmitirTicket 1;

--Inventario (el trigger descuenta las piezas vendidas)
SELECT * FROM V_INVENTARIO ORDER BY nombre;

--7. RECETAS EMITIDAS POR EL MEDICO

--Todas las recetas de todos los medicos
SELECT * FROM V_HISTORIAL_RECETAS ORDER BY doctor, fecha;

--Pasando el nombre completo de un medico
EXEC sp_RecetasMedico 'Alejandro García Ruiz';

--Pasando la cedula
EXEC sp_RecetasMedico '10258324';

--8. BITACORA: HISTORIAL DE LAS CITAS DE LOS PACIENTES

--Toda la bitacora con el nombre real de quien hizo cada movimiento
SELECT * FROM V_BITACORA_CITAS ORDER BY folio_cita, fecha_mov;

--Pasando el id de un paciente (lo que pide la rubrica)
EXEC sp_HistorialCitasPaciente 1, NULL;

--9. PROCEDIMIENTOS ALMACENADOS (6)

--SP 1: sp_Login: valida usuario y contrasena y regresa el nombre real (para la esquina de la app)
EXEC sp_Login 'maria.lopez', 'Paciente2026!';

--SP 2: sp_CitasMedico: citas atendidas y pendientes por atender de un medico, pasando su nombre completo
EXEC sp_CitasMedico 'Alejandro García Ruiz';

--SP 3: sp_RecetasMedico: recetas emitidas por un medico, pasando su nombre completo o su cedula
EXEC sp_RecetasMedico 'Alejandro García Ruiz';
EXEC sp_RecetasMedico '10258324';

--SP 4: sp_HistorialCitasPaciente: bitacora de las citas de un paciente con su diagnostico (id o nombre)
EXEC sp_HistorialCitasPaciente 1, NULL;

--SP 5: sp_CitasPaciente: todas las citas de un paciente y su estatus (id o nombre completo)
EXEC sp_CitasPaciente 1, NULL;
EXEC sp_CitasPaciente NULL, 'María Fernanda López Ruiz';

--SP 6: sp_EmitirTicket: encabezado, detalle y total a pagar de un ticket (usa las funciones de subtotal y total)
EXEC sp_EmitirTicket 1;

--10. TRIGGERS (6)

--Trigger 1: TR_CITA_AGENDAR (AFTER INSERT en CITA)
--Valida las reglas de la agenda y guarda el primer movimiento de cada cita en la bitacora
SELECT id_historial, fecha_mov, usuario, folio_cita, fecha_cita, hora_cita, estatus_anterior, estatus_cita
FROM BITACORA_HISTORIAL_CITA
WHERE estatus_anterior IS NULL
ORDER BY folio_cita;

--Trigger 2: TR_CITA_ESTATUS (AFTER UPDATE en CITA)
--No deja reagendar, valida cada cambio de estatus y lo guarda en la bitacora
SELECT id_historial, fecha_mov, usuario, folio_cita, estatus_anterior, estatus_cita, folio_receta, politica_cancela, monto_devuelto
FROM BITACORA_HISTORIAL_CITA
WHERE estatus_anterior IS NOT NULL
ORDER BY folio_cita, fecha_mov;

--Trigger 3: TR_PAGO_CITA (AFTER INSERT en PAGO_CITA)
--Valida el pago (8 horas y monto exacto), pone la cita como pagada y genera su ticket
SELECT PAGO_CITA.folio_cita, PAGO_CITA.monto, PAGO_CITA.fecha_pago, CITA.estatus,
TICKET_CITA.folio_ticket, TICKET_CITA.subtotal, TICKET_CITA.total
FROM PAGO_CITA
JOIN CITA ON CITA.folio_cita = PAGO_CITA.folio_cita
LEFT JOIN TICKET_CITA ON TICKET_CITA.folio_cita = PAGO_CITA.folio_cita
ORDER BY PAGO_CITA.folio_cita;

--Trigger 4: TR_CANCELACION (AFTER INSERT, UPDATE en CANCELACION)
--Calcula la politica 100/50/0, descuenta lo devuelto del ticket y cancela la cita
SELECT CANCELACION.folio_cita, CANCELACION.solicitada_por, CANCELACION.estado, CANCELACION.aplica_politica,
CANCELACION.porcentaje_devolucion, CANCELACION.monto_devuelto, CITA.estatus,
TICKET_CITA.subtotal, TICKET_CITA.monto_devuelto AS devuelto_en_ticket, TICKET_CITA.total
FROM CANCELACION
JOIN CITA ON CITA.folio_cita = CANCELACION.folio_cita
LEFT JOIN TICKET_CITA ON TICKET_CITA.folio_cita = CANCELACION.folio_cita
ORDER BY CANCELACION.folio_cita;

--Trigger 5: TR_RECETA (AFTER INSERT en RECETA)
--Valida que la cita este pagada, sea de ese dia y tenga historial; despues la marca como Atendida
SELECT RECETA.folio_receta, RECETA.fecha, RECETA.folio_cita, CITA.fecha_cita, CITA.estatus,
BITACORA_HISTORIAL_CITA.estatus_anterior, BITACORA_HISTORIAL_CITA.estatus_cita
FROM RECETA
JOIN CITA ON CITA.folio_cita = RECETA.folio_cita
LEFT JOIN BITACORA_HISTORIAL_CITA ON BITACORA_HISTORIAL_CITA.folio_receta = RECETA.folio_receta
ORDER BY RECETA.folio_receta;

--Trigger 6: TR_PAGO_MEDICAMENTO_VENTA (AFTER INSERT en PAGO_MEDICAMENTO)
--Valida y descuenta el stock y recalcula el ticket: el subtotal es la suma de lo vendido
SELECT TICKET.id_ticket, TICKET.subtotal_medicamentos,
SUM(PAGO_MEDICAMENTO.cantidad * PAGO_MEDICAMENTO.precio_unitario) AS suma_del_detalle,
TICKET.subtotal_servicios, TICKET.total
FROM TICKET
LEFT JOIN PAGO_MEDICAMENTO ON PAGO_MEDICAMENTO.id_ticket = TICKET.id_ticket
GROUP BY TICKET.id_ticket, TICKET.subtotal_medicamentos, TICKET.subtotal_servicios, TICKET.total
ORDER BY TICKET.id_ticket;

--Piezas vendidas de cada medicamento y su stock actual
SELECT * FROM V_INVENTARIO ORDER BY nombre;

--11. HISTORIAL DE CITAS DEL PACIENTE

--Todas las citas de todos los pacientes con su estatus
SELECT * FROM V_CITAS_PACIENTE ORDER BY id_paciente, fecha_cita;

--Pasando el id del paciente
EXEC sp_CitasPaciente 1, NULL;

--Pasando el nombre completo
EXEC sp_CitasPaciente NULL, 'María Fernanda López Ruiz';
GO
