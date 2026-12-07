--Proyecto final Bases de Datos: SGBD Hospital
--Script 04: vistas (se corre despues de las funciones)

USE HospitalDB;
GO

--Datos del paciente con su usuario y edad
CREATE VIEW V_DATOS_PACIENTE AS
SELECT PACIENTE.id_paciente,
PACIENTE.nombre + ' ' + PACIENTE.ap_paterno + ' ' + ISNULL(PACIENTE.ap_materno, '') AS paciente,
USUARIO.username,
PACIENTE.curp,
PACIENTE.fecha_nacimiento,
dbo.fn_EdadPaciente(PACIENTE.id_paciente, GETDATE()) AS edad,
PACIENTE.sexo,
PACIENTE.tipo_sangre,
PACIENTE.telefono,
PACIENTE.correo,
PACIENTE.fecha_registro
FROM PACIENTE
JOIN USUARIO ON USUARIO.id_usuario = PACIENTE.id_usuario;
GO

--Citas del paciente con lo que pago y lo que se le devolvio
CREATE VIEW V_CITAS_PACIENTE AS
SELECT CITA.folio_cita,
PACIENTE.id_paciente,
PACIENTE.nombre + ' ' + PACIENTE.ap_paterno + ' ' + ISNULL(PACIENTE.ap_materno, '') AS paciente,
CITA.fecha_cita,
CITA.hora_cita,
ESPECIALIDAD.nombre AS especialidad,
EMPLEADO.nombre + ' ' + EMPLEADO.ap_paterno AS doctor,
CONSULTORIO.numero AS consultorio,
CITA.costo,
CITA.linea_pago,
CITA.fecha_registro,
DATEADD(HOUR, 8, CITA.fecha_registro) AS fecha_limite_pago,
CITA.estatus,
PAGO_CITA.monto AS monto_pagado,
CANCELACION.monto_devuelto
FROM CITA
JOIN PACIENTE ON PACIENTE.id_paciente = CITA.id_paciente
JOIN DOCTOR ON DOCTOR.num_empleado = CITA.num_empleado_doctor
JOIN EMPLEADO ON EMPLEADO.num_empleado = DOCTOR.num_empleado
JOIN ESPECIALIDAD ON ESPECIALIDAD.id_especialidad = DOCTOR.id_especialidad
JOIN CONSULTORIO ON CONSULTORIO.id_consultorio = DOCTOR.id_consultorio
LEFT JOIN PAGO_CITA ON PAGO_CITA.folio_cita = CITA.folio_cita
LEFT JOIN CANCELACION ON CANCELACION.folio_cita = CITA.folio_cita AND CANCELACION.estado = 'Aprobada';
GO

--Comprobante de la cita con sus leyendas
CREATE VIEW V_COMPROBANTE_CITA AS
SELECT CITA.folio_cita,
PACIENTE.id_paciente,
PACIENTE.nombre + ' ' + PACIENTE.ap_paterno + ' ' + ISNULL(PACIENTE.ap_materno, '') AS paciente,
CITA.fecha_cita,
CITA.hora_cita AS horario,
CONSULTORIO.numero AS consultorio,
ESPECIALIDAD.nombre AS especialidad,
EMPLEADO.nombre + ' ' + EMPLEADO.ap_paterno + ' ' + ISNULL(EMPLEADO.ap_materno, '') AS doctor,
CITA.costo,
CITA.linea_pago,
DATEADD(HOUR, 8, CITA.fecha_registro) AS pagar_antes_de,
'Tiene 8 horas a partir de que agendo para realizar su pago; si no paga, la cita se cancela.' AS leyenda_pago,
'Cancelacion con 48 h o mas: se devuelve el 100%. Entre 24 y 48 h: 50%. Menos de 24 h: 0%.' AS leyenda_cancelacion
FROM CITA
JOIN PACIENTE ON PACIENTE.id_paciente = CITA.id_paciente
JOIN DOCTOR ON DOCTOR.num_empleado = CITA.num_empleado_doctor
JOIN EMPLEADO ON EMPLEADO.num_empleado = DOCTOR.num_empleado
JOIN ESPECIALIDAD ON ESPECIALIDAD.id_especialidad = DOCTOR.id_especialidad
JOIN CONSULTORIO ON CONSULTORIO.id_consultorio = DOCTOR.id_consultorio;
GO

--Doctores con especialidad, consultorio y horario
CREATE VIEW V_DOCTORES AS
SELECT DOCTOR.num_empleado,
EMPLEADO.nombre + ' ' + EMPLEADO.ap_paterno + ' ' + ISNULL(EMPLEADO.ap_materno, '') AS doctor,
DOCTOR.cedula_profesional,
ESPECIALIDAD.id_especialidad,
ESPECIALIDAD.nombre AS especialidad,
ESPECIALIDAD.costo_consulta,
CONSULTORIO.numero AS consultorio,
CONSULTORIO.piso,
DOCTOR.hora_entrada,
DOCTOR.hora_salida,
CASE WHEN DOCTOR.hora_entrada < '14:00' THEN 'Matutino' ELSE 'Vespertino' END AS turno,
EMPLEADO.telefono,
EMPLEADO.correo,
USUARIO.username,
USUARIO.activo
FROM DOCTOR
JOIN EMPLEADO ON EMPLEADO.num_empleado = DOCTOR.num_empleado
JOIN USUARIO ON USUARIO.id_usuario = EMPLEADO.id_usuario
JOIN ESPECIALIDAD ON ESPECIALIDAD.id_especialidad = DOCTOR.id_especialidad
JOIN CONSULTORIO ON CONSULTORIO.id_consultorio = DOCTOR.id_consultorio;
GO

--Doctores de cada consultorio
CREATE VIEW V_CONSULTORIOS_DOCTORES AS
SELECT CONSULTORIO.numero AS consultorio,
CONSULTORIO.piso,
DOCTOR.num_empleado,
EMPLEADO.nombre + ' ' + EMPLEADO.ap_paterno AS doctor,
ESPECIALIDAD.nombre AS especialidad,
DOCTOR.hora_entrada,
DOCTOR.hora_salida,
CASE WHEN DOCTOR.hora_entrada < '14:00' THEN 'Matutino' WHEN DOCTOR.hora_entrada IS NULL THEN 'Sin doctor' ELSE 'Vespertino' END AS turno
FROM CONSULTORIO
LEFT JOIN DOCTOR ON DOCTOR.id_consultorio = CONSULTORIO.id_consultorio
LEFT JOIN EMPLEADO ON EMPLEADO.num_empleado = DOCTOR.num_empleado
LEFT JOIN ESPECIALIDAD ON ESPECIALIDAD.id_especialidad = DOCTOR.id_especialidad;
GO

--Especialidades con cuantos doctores activos tienen
CREATE VIEW V_ESPECIALIDADES AS
SELECT ESPECIALIDAD.id_especialidad,
ESPECIALIDAD.nombre AS especialidad,
ESPECIALIDAD.costo_consulta,
COUNT(USUARIO.id_usuario) AS doctores_activos
FROM ESPECIALIDAD
LEFT JOIN DOCTOR ON DOCTOR.id_especialidad = ESPECIALIDAD.id_especialidad
LEFT JOIN EMPLEADO ON EMPLEADO.num_empleado = DOCTOR.num_empleado
LEFT JOIN USUARIO ON USUARIO.id_usuario = EMPLEADO.id_usuario AND USUARIO.activo = 1
GROUP BY ESPECIALIDAD.id_especialidad, ESPECIALIDAD.nombre, ESPECIALIDAD.costo_consulta;
GO

--Citas pagadas que el doctor tiene pendientes
CREATE VIEW V_CITAS_PENDIENTES_DOCTOR AS
SELECT CITA.num_empleado_doctor,
CITA.folio_cita,
CITA.fecha_cita,
CITA.hora_cita,
PACIENTE.id_paciente,
PACIENTE.nombre + ' ' + PACIENTE.ap_paterno + ' ' + ISNULL(PACIENTE.ap_materno, '') AS paciente,
dbo.fn_EdadPaciente(PACIENTE.id_paciente, CITA.fecha_cita) AS edad,
CONSULTORIO.numero AS consultorio,
CITA.estatus
FROM CITA
JOIN PACIENTE ON PACIENTE.id_paciente = CITA.id_paciente
JOIN DOCTOR ON DOCTOR.num_empleado = CITA.num_empleado_doctor
JOIN CONSULTORIO ON CONSULTORIO.id_consultorio = DOCTOR.id_consultorio
WHERE CITA.estatus = 'Pagada pendiente por atender'
AND CITA.fecha_cita >= CAST(GETDATE() AS DATE);
GO

--Citas que el doctor ya termino
CREATE VIEW V_HISTORIAL_CITAS_DOCTOR AS
SELECT CITA.num_empleado_doctor,
CITA.folio_cita,
CITA.fecha_cita,
CITA.hora_cita,
PACIENTE.id_paciente,
PACIENTE.nombre + ' ' + PACIENTE.ap_paterno AS paciente,
CITA.estatus,
RECETA.folio_receta,
RECETA.diagnostico
FROM CITA
JOIN PACIENTE ON PACIENTE.id_paciente = CITA.id_paciente
LEFT JOIN RECETA ON RECETA.folio_cita = CITA.folio_cita
WHERE CITA.estatus NOT IN ('Agendada pendiente de pago', 'Pagada pendiente por atender');
GO

--Datos de la receta
CREATE VIEW V_RECETA AS
SELECT RECETA.folio_receta,
RECETA.fecha,
RECETA.folio_cita,
DOCTOR.num_empleado,
EMPLEADO.nombre + ' ' + EMPLEADO.ap_paterno + ' ' + ISNULL(EMPLEADO.ap_materno, '') AS doctor,
DOCTOR.cedula_profesional,
ESPECIALIDAD.nombre AS especialidad,
PACIENTE.id_paciente,
PACIENTE.nombre + ' ' + PACIENTE.ap_paterno + ' ' + ISNULL(PACIENTE.ap_materno, '') AS paciente,
PACIENTE.correo AS correo_paciente,
dbo.fn_EdadPaciente(PACIENTE.id_paciente, RECETA.fecha) AS edad,
RECETA.diagnostico,
RECETA.tratamiento,
RECETA.observaciones
FROM RECETA
JOIN CITA ON CITA.folio_cita = RECETA.folio_cita
JOIN PACIENTE ON PACIENTE.id_paciente = CITA.id_paciente
JOIN DOCTOR ON DOCTOR.num_empleado = CITA.num_empleado_doctor
JOIN EMPLEADO ON EMPLEADO.num_empleado = DOCTOR.num_empleado
JOIN ESPECIALIDAD ON ESPECIALIDAD.id_especialidad = DOCTOR.id_especialidad;
GO

--Medicamentos de cada receta
CREATE VIEW V_RECETA_MEDICAMENTOS AS
SELECT RECETA.folio_receta,
RECETA.fecha,
PACIENTE.id_paciente,
PACIENTE.nombre + ' ' + PACIENTE.ap_paterno AS paciente,
RECETA_MEDICAMENTO.medicamento,
RECETA_MEDICAMENTO.dosis,
RECETA_MEDICAMENTO.duracion
FROM RECETA_MEDICAMENTO
JOIN RECETA ON RECETA.folio_receta = RECETA_MEDICAMENTO.folio_receta
JOIN CITA ON CITA.folio_cita = RECETA.folio_cita
JOIN PACIENTE ON PACIENTE.id_paciente = CITA.id_paciente;
GO

--Recetas de cada paciente
CREATE VIEW V_HISTORIAL_RECETAS AS
SELECT PACIENTE.id_paciente,
PACIENTE.nombre + ' ' + PACIENTE.ap_paterno AS paciente,
RECETA.folio_receta,
RECETA.fecha,
EMPLEADO.nombre + ' ' + EMPLEADO.ap_paterno AS doctor,
RECETA.diagnostico,
RECETA.tratamiento,
COUNT(RECETA_MEDICAMENTO.id_renglon) AS num_medicamentos
FROM RECETA
JOIN CITA ON CITA.folio_cita = RECETA.folio_cita
JOIN PACIENTE ON PACIENTE.id_paciente = CITA.id_paciente
JOIN EMPLEADO ON EMPLEADO.num_empleado = CITA.num_empleado_doctor
LEFT JOIN RECETA_MEDICAMENTO ON RECETA_MEDICAMENTO.folio_receta = RECETA.folio_receta
GROUP BY PACIENTE.id_paciente, PACIENTE.nombre, PACIENTE.ap_paterno, RECETA.folio_receta, RECETA.fecha,
EMPLEADO.nombre, EMPLEADO.ap_paterno, RECETA.diagnostico, RECETA.tratamiento;
GO

--Historial medico del paciente
CREATE VIEW V_HISTORIAL_MEDICO AS
SELECT HISTORIAL_MEDICO.id_historial,
PACIENTE.id_paciente,
PACIENTE.nombre + ' ' + PACIENTE.ap_paterno + ' ' + ISNULL(PACIENTE.ap_materno, '') AS paciente,
PACIENTE.tipo_sangre,
HISTORIAL_MEDICO.fecha,
dbo.fn_EdadPaciente(PACIENTE.id_paciente, HISTORIAL_MEDICO.fecha) AS edad,
HISTORIAL_MEDICO.peso,
HISTORIAL_MEDICO.estatura,
HISTORIAL_MEDICO.presion,
HISTORIAL_MEDICO.temperatura,
HISTORIAL_MEDICO.alergias,
HISTORIAL_MEDICO.padecimientos_previos,
HISTORIAL_MEDICO.observaciones
FROM HISTORIAL_MEDICO
JOIN PACIENTE ON PACIENTE.id_paciente = HISTORIAL_MEDICO.id_paciente;
GO

--Usuarios con su nombre real
CREATE VIEW V_USUARIOS AS
SELECT USUARIO.id_usuario,
USUARIO.username,
USUARIO.rol,
USUARIO.activo,
USUARIO.fecha_alta,
PACIENTE.id_paciente,
EMPLEADO.num_empleado,
CASE
WHEN PACIENTE.id_paciente IS NOT NULL THEN PACIENTE.nombre + ' ' + PACIENTE.ap_paterno
WHEN EMPLEADO.num_empleado IS NOT NULL THEN EMPLEADO.nombre + ' ' + EMPLEADO.ap_paterno
ELSE 'Administrador'
END AS nombre_completo
FROM USUARIO
LEFT JOIN PACIENTE ON PACIENTE.id_usuario = USUARIO.id_usuario
LEFT JOIN EMPLEADO ON EMPLEADO.id_usuario = USUARIO.id_usuario;
GO

--Todas las citas para la recepcion
CREATE VIEW V_CITAS_RECEPCION AS
SELECT CITA.folio_cita,
CITA.fecha_cita,
CITA.hora_cita,
PACIENTE.id_paciente,
PACIENTE.nombre + ' ' + PACIENTE.ap_paterno AS paciente,
EMPLEADO.nombre + ' ' + EMPLEADO.ap_paterno AS doctor,
ESPECIALIDAD.nombre AS especialidad,
CONSULTORIO.numero AS consultorio,
CITA.costo,
CITA.estatus,
CASE WHEN PAGO_CITA.id_pago IS NULL THEN 'No' ELSE 'Si' END AS pagada,
PAGO_CITA.metodo_pago,
PAGO_CITA.fecha_pago,
CANCELACION.monto_devuelto
FROM CITA
JOIN PACIENTE ON PACIENTE.id_paciente = CITA.id_paciente
JOIN DOCTOR ON DOCTOR.num_empleado = CITA.num_empleado_doctor
JOIN EMPLEADO ON EMPLEADO.num_empleado = DOCTOR.num_empleado
JOIN ESPECIALIDAD ON ESPECIALIDAD.id_especialidad = DOCTOR.id_especialidad
JOIN CONSULTORIO ON CONSULTORIO.id_consultorio = DOCTOR.id_consultorio
LEFT JOIN PAGO_CITA ON PAGO_CITA.folio_cita = CITA.folio_cita
LEFT JOIN CANCELACION ON CANCELACION.folio_cita = CITA.folio_cita AND CANCELACION.estado = 'Aprobada';
GO

--Cancelaciones de citas
CREATE VIEW V_CANCELACIONES AS
SELECT CANCELACION.id_cancelacion,
CANCELACION.folio_cita,
CITA.fecha_cita,
CITA.hora_cita,
PACIENTE.id_paciente,
PACIENTE.nombre + ' ' + PACIENTE.ap_paterno AS paciente,
EMPLEADO.nombre + ' ' + EMPLEADO.ap_paterno AS doctor,
CANCELACION.solicitada_por,
CASE
WHEN CANCELACION.solicitada_por = 'Paciente' THEN PACIENTE.nombre + ' ' + PACIENTE.ap_paterno
WHEN CANCELACION.solicitada_por = 'Doctor' THEN EMPLEADO.nombre + ' ' + EMPLEADO.ap_paterno
ELSE 'Sistema (falta de pago)'
END AS solicitante,
CANCELACION.motivo,
CANCELACION.fecha_solicitud,
CANCELACION.estado,
(SELECT EMPLEADO.nombre + ' ' + EMPLEADO.ap_paterno FROM EMPLEADO WHERE EMPLEADO.num_empleado = CANCELACION.aprobada_por) AS resolvio,
CANCELACION.aplica_politica,
CANCELACION.porcentaje_devolucion,
CANCELACION.monto_devuelto
FROM CANCELACION
JOIN CITA ON CITA.folio_cita = CANCELACION.folio_cita
JOIN PACIENTE ON PACIENTE.id_paciente = CITA.id_paciente
JOIN EMPLEADO ON EMPLEADO.num_empleado = CITA.num_empleado_doctor;
GO

--Inventario de medicamentos
CREATE VIEW V_INVENTARIO AS
SELECT MEDICAMENTO.id_medicamento,
MEDICAMENTO.nombre,
MEDICAMENTO.presentacion,
MEDICAMENTO.precio,
MEDICAMENTO.stock,
ISNULL(SUM(PAGO_MEDICAMENTO.cantidad), 0) AS piezas_vendidas,
CASE
WHEN MEDICAMENTO.stock = 0 THEN 'Agotado'
WHEN MEDICAMENTO.stock < 20 THEN 'Stock bajo'
ELSE 'Disponible'
END AS estado_stock
FROM MEDICAMENTO
LEFT JOIN PAGO_MEDICAMENTO ON PAGO_MEDICAMENTO.id_medicamento = MEDICAMENTO.id_medicamento
GROUP BY MEDICAMENTO.id_medicamento, MEDICAMENTO.nombre, MEDICAMENTO.presentacion, MEDICAMENTO.precio, MEDICAMENTO.stock;
GO

--Servicios y medicamentos de cada ticket
CREATE VIEW V_TICKET_DETALLE AS
SELECT PAGO_SERVICIO.id_ticket,
'Servicio' AS tipo,
SERVICIO.nombre AS concepto,
PAGO_SERVICIO.cantidad,
PAGO_SERVICIO.precio_unitario,
PAGO_SERVICIO.cantidad * PAGO_SERVICIO.precio_unitario AS subtotal
FROM PAGO_SERVICIO
JOIN SERVICIO ON SERVICIO.id_servicio = PAGO_SERVICIO.id_servicio
UNION ALL
SELECT PAGO_MEDICAMENTO.id_ticket,
'Medicamento' AS tipo,
MEDICAMENTO.nombre + ' ' + MEDICAMENTO.presentacion AS concepto,
PAGO_MEDICAMENTO.cantidad,
PAGO_MEDICAMENTO.precio_unitario,
PAGO_MEDICAMENTO.cantidad * PAGO_MEDICAMENTO.precio_unitario AS subtotal
FROM PAGO_MEDICAMENTO
JOIN MEDICAMENTO ON MEDICAMENTO.id_medicamento = PAGO_MEDICAMENTO.id_medicamento;
GO

--Tickets de venta
CREATE VIEW V_TICKETS AS
SELECT TICKET.id_ticket,
TICKET.fecha,
EMPLEADO.nombre + ' ' + EMPLEADO.ap_paterno AS cobro,
TICKET.id_paciente,
CASE
WHEN TICKET.id_paciente IS NOT NULL THEN PACIENTE.nombre + ' ' + PACIENTE.ap_paterno
ELSE ISNULL(TICKET.nombre_cliente, 'Publico en general')
END AS cliente,
TICKET.metodo_pago,
TICKET.subtotal_servicios,
TICKET.subtotal_medicamentos,
TICKET.total
FROM TICKET
JOIN EMPLEADO ON EMPLEADO.num_empleado = TICKET.num_empleado
LEFT JOIN PACIENTE ON PACIENTE.id_paciente = TICKET.id_paciente;
GO

--Tickets de las citas
CREATE VIEW V_TICKETS_CITA AS
SELECT TICKET_CITA.folio_ticket,
TICKET_CITA.fecha,
TICKET_CITA.folio_cita,
CITA.id_paciente,
TICKET_CITA.paciente,
TICKET_CITA.doctor,
TICKET_CITA.especialidad,
TICKET_CITA.consultorio,
TICKET_CITA.fecha_cita,
TICKET_CITA.hora_cita,
TICKET_CITA.metodo_pago,
dbo.fn_NombreMovimiento(TICKET_CITA.usuario, CITA.id_paciente, CITA.num_empleado_doctor) AS registro,
TICKET_CITA.subtotal,
TICKET_CITA.monto_devuelto,
TICKET_CITA.total,
CITA.estatus AS estatus_actual
FROM TICKET_CITA
LEFT JOIN CITA ON CITA.folio_cita = TICKET_CITA.folio_cita;
GO

--Movimientos de las citas
CREATE VIEW V_BITACORA_CITAS AS
SELECT BITACORA_HISTORIAL_CITA.id_historial,
BITACORA_HISTORIAL_CITA.fecha_mov,
BITACORA_HISTORIAL_CITA.folio_cita,
dbo.fn_NombreMovimiento(BITACORA_HISTORIAL_CITA.usuario, BITACORA_HISTORIAL_CITA.id_paciente, BITACORA_HISTORIAL_CITA.id_doctor) AS realizado_por,
BITACORA_HISTORIAL_CITA.usuario,
BITACORA_HISTORIAL_CITA.maquina_ip,
BITACORA_HISTORIAL_CITA.id_paciente,
PACIENTE.nombre + ' ' + PACIENTE.ap_paterno + ' ' + ISNULL(PACIENTE.ap_materno, '') AS paciente,
BITACORA_HISTORIAL_CITA.id_doctor,
EMPLEADO.nombre + ' ' + EMPLEADO.ap_paterno + ' ' + ISNULL(EMPLEADO.ap_materno, '') AS doctor,
BITACORA_HISTORIAL_CITA.id_especialidad,
BITACORA_HISTORIAL_CITA.especialidad,
BITACORA_HISTORIAL_CITA.consultorio,
BITACORA_HISTORIAL_CITA.fecha_cita,
BITACORA_HISTORIAL_CITA.hora_cita,
BITACORA_HISTORIAL_CITA.estatus_anterior,
BITACORA_HISTORIAL_CITA.estatus_cita,
BITACORA_HISTORIAL_CITA.costo,
BITACORA_HISTORIAL_CITA.folio_receta,
BITACORA_HISTORIAL_CITA.politica_cancela,
BITACORA_HISTORIAL_CITA.monto_devuelto
FROM BITACORA_HISTORIAL_CITA
LEFT JOIN PACIENTE ON PACIENTE.id_paciente = BITACORA_HISTORIAL_CITA.id_paciente
LEFT JOIN EMPLEADO ON EMPLEADO.num_empleado = BITACORA_HISTORIAL_CITA.id_doctor;
GO

--Total que pago un paciente en citas (usa una vista)
CREATE FUNCTION fn_TotalPagadoPaciente (@id_paciente INT)
RETURNS DECIMAL(10,2)
AS
BEGIN
DECLARE @total DECIMAL(10,2);
SELECT @total = SUM(ISNULL(monto_pagado, 0) - ISNULL(monto_devuelto, 0))
FROM V_CITAS_PACIENTE
WHERE id_paciente = @id_paciente;
RETURN ISNULL(@total, 0);
END
GO

--Medicamentos con poco stock (usa una vista)
CREATE FUNCTION fn_MedicamentosBajoMinimo (@minimo INT)
RETURNS TABLE
AS
RETURN (
SELECT id_medicamento,
nombre,
presentacion,
stock,
piezas_vendidas,
estado_stock
FROM V_INVENTARIO
WHERE stock < @minimo
);
GO
