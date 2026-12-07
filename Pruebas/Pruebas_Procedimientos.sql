--Proyecto final Bases de Datos: SGBD Hospital
--Pruebas de los procedimientos almacenados (se corre despues del script 06)
--Primero los que deben fallar y despues los que deben funcionar (con ROLLBACK para no dejar cambios)

USE HospitalDB;
GO

--DEBEN FALLAR

--Contrasena incorrecta
EXEC sp_Login 'maria.lopez', 'otra';
GO

--Rol que no es de empleado
EXEC sp_AltaEmpleado 'prueba.admin', 'Prueba2026!', 'Admin', 'Juan', 'Perez', 'Lopez', 'PELJ900101HDFRPN01', '5511111111', 'juan.prueba@hospital.mx';
GO

--Doctor sin cedula ni horario
EXEC sp_AltaEmpleado 'prueba.doctor', 'Prueba2026!', 'Doctor', 'Juan', 'Perez', 'Lopez', 'PELJ900101HDFRPN01', '5511111111', 'juan.prueba@hospital.mx';
GO

--Doctor que no existe
DECLARE @fecha DATE = DATEADD(DAY, 5, CAST(GETDATE() AS DATE));
EXEC sp_AgendarCita 2, 999, @fecha, '10:00';
GO

--Fuera del horario del doctor (lo rechaza el trigger)
DECLARE @fecha DATE = DATEADD(DAY, 5, CAST(GETDATE() AS DATE));
EXEC sp_AgendarCita 2, 3, @fecha, '16:00';
GO

--Pagar una cita cancelada
EXEC sp_PagarCita 24, 'Efectivo';
GO

--Cancelar la cita de otro paciente (la cita 12 es del paciente 1)
EXEC sp_CancelarCitaPaciente 12, 2, 'Prueba';
GO

--Cancelar la cita de otro doctor (la cita 12 es del doctor 7)
EXEC sp_SolicitarCancelacionDoctor 12, 3, 'Prueba';
GO

--Aprobar una cancelacion con un doctor en lugar de una recepcionista
DECLARE @id INT = (SELECT CANCELACION.id_cancelacion FROM CANCELACION WHERE CANCELACION.folio_cita = 13 AND CANCELACION.estado = 'Pendiente');
EXEC sp_ResolverCancelacion @id, 3, 1;
GO

--Marcar No acudio antes de que pase el dia de la cita
EXEC sp_MarcarNoAcudio 12;
GO

--Historial sin cita pagada hoy
EXEC sp_RegistrarHistorial 3, 70, 1.70, '120/80', 36.5, 'Ninguna', 'Ninguno', 'Prueba';
GO

--Receta de la cita de otro doctor
EXEC sp_GenerarReceta 12, 3, 'Prueba', 'Prueba', NULL;
GO

--Agregar medicamento a una receta de otro dia
EXEC sp_AgregarMedicamentoReceta 1, 'Paracetamol 500 mg', '1 cada 8 horas', '3 dias';
GO

--Dar de baja a un doctor con citas pendientes (doctor 7)
DECLARE @id_usuario INT = (SELECT EMPLEADO.id_usuario FROM EMPLEADO WHERE EMPLEADO.num_empleado = 7);
EXEC sp_BajaUsuario @id_usuario;
GO

--Vender mas piezas de las que hay
EXEC sp_AgregarMedicamentoTicket 1, 15, 500;
GO

--Devolver un medicamento que no esta en el ticket
EXEC sp_DevolverMedicamento 1, 15;
GO

--Surtir 0 piezas
EXEC sp_SurtirMedicamento 1, 0;
GO

--Citas de un doctor que no existe
EXEC sp_CitasMedico 'Doctor Inventado';
GO

--Historial sin id ni nombre del paciente
EXEC sp_HistorialCitasPaciente;
GO

--Emitir un ticket que no existe
EXEC sp_EmitirTicket 999;
GO

--DEBEN FUNCIONAR

--Login: regresa el nombre real
EXEC sp_Login 'maria.lopez', 'Paciente2026!';
GO

--Paciente nuevo: se registra, agenda, paga y cancela
BEGIN TRAN;
DECLARE @id_paciente INT, @folio INT;
DECLARE @fecha DATE = DATEADD(DAY, 5, CAST(GETDATE() AS DATE));
EXEC sp_RegistrarPaciente 'prueba.paciente', 'Paciente2026!', 'Laura', 'Mendez', 'Rios', 'MERL950505MDFNSR01', '1995-05-05', 'F', 'A+', '5522222222', 'laura.prueba@gmail.com';
SET @id_paciente = (SELECT MAX(PACIENTE.id_paciente) FROM PACIENTE);
EXEC sp_AgendarCita @id_paciente, 3, @fecha, '10:00';
SET @folio = (SELECT MAX(CITA.folio_cita) FROM CITA);
EXEC sp_PagarCita @folio, 'Tarjeta';
EXEC sp_CancelarCitaPaciente @folio, @id_paciente, 'Prueba';
SELECT * FROM V_BITACORA_CITAS WHERE V_BITACORA_CITAS.folio_cita = @folio;
ROLLBACK TRAN;
GO

--Alta de un doctor y de una recepcionista
BEGIN TRAN;
EXEC sp_AltaEmpleado 'dr.prueba', 'Doctor2026!', 'Doctor', 'Carlos', 'Nava', 'Ruiz', 'NARC850303HDFVZR01', '5533333333', 'dr.prueba@hospital.mx', '99887766', 1, 1, '14:00', '21:00';
EXEC sp_AltaEmpleado 'recep.prueba', 'Recep2026!', 'Recepcionista', 'Ana', 'Soto', 'Gil', 'SOGA920202MDFTLN01', '5544444444', 'ana.prueba@hospital.mx';
SELECT * FROM V_DOCTORES WHERE V_DOCTORES.username = 'dr.prueba';
ROLLBACK TRAN;
GO

--Baja de un paciente sin citas pendientes (paciente 3)
BEGIN TRAN;
DECLARE @id_usuario INT = (SELECT PACIENTE.id_usuario FROM PACIENTE WHERE PACIENTE.id_paciente = 3);
EXEC sp_BajaUsuario @id_usuario;
SELECT * FROM V_USUARIOS WHERE V_USUARIOS.id_usuario = @id_usuario;
ROLLBACK TRAN;
GO

--El doctor 7 pide cancelar la cita 12 y la recepcionista (empleado 1) la aprueba
BEGIN TRAN;
DECLARE @id INT;
EXEC sp_SolicitarCancelacionDoctor 12, 7, 'Prueba';
SET @id = (SELECT MAX(CANCELACION.id_cancelacion) FROM CANCELACION);
EXEC sp_ResolverCancelacion @id, 1, 1;
SELECT * FROM V_TICKETS_CITA WHERE V_TICKETS_CITA.folio_cita = 12;
ROLLBACK TRAN;
GO

--La recepcionista rechaza la cancelacion pendiente de la cita 13
BEGIN TRAN;
DECLARE @id INT = (SELECT CANCELACION.id_cancelacion FROM CANCELACION WHERE CANCELACION.folio_cita = 13 AND CANCELACION.estado = 'Pendiente');
EXEC sp_ResolverCancelacion @id, 1, 0;
SELECT CITA.folio_cita, CITA.estatus FROM CITA WHERE CITA.folio_cita = 13;
ROLLBACK TRAN;
GO

--Cancelacion por falta de pago (cita registrada hace 9 horas)
BEGIN TRAN;
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, fecha_registro, costo, linea_pago)
VALUES (2, 3, DATEADD(DAY, 5, CAST(GETDATE() AS DATE)), '10:00', DATEADD(HOUR, -9, GETDATE()), 900, 'LPPRUEBA0201');
EXEC sp_CancelarFaltaPago;
SELECT * FROM V_CANCELACIONES WHERE V_CANCELACIONES.solicitada_por = 'Sistema';
ROLLBACK TRAN;
GO

--Consulta de hoy: pago, historial, receta y medicamento
--Solo para la prueba se apaga el trigger de agendar (no deja agendar para hoy)
BEGIN TRAN;
DECLARE @folio INT, @receta INT;
DISABLE TRIGGER TR_CITA_AGENDAR ON CITA;
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, costo, linea_pago)
VALUES (2, 3, CAST(GETDATE() AS DATE), '07:00', 900, 'LPPRUEBA0202');
SET @folio = SCOPE_IDENTITY();
ENABLE TRIGGER TR_CITA_AGENDAR ON CITA;
EXEC sp_PagarCita @folio, 'Efectivo';
EXEC sp_RegistrarHistorial 2, 72.5, 1.68, '120/80', 36.5, 'Ninguna', 'Ninguno', 'Prueba';
EXEC sp_GenerarReceta @folio, 3, 'Revision general', 'Reposo', NULL;
SET @receta = (SELECT RECETA.folio_receta FROM RECETA WHERE RECETA.folio_cita = @folio);
EXEC sp_AgregarMedicamentoReceta @receta, 'Paracetamol 500 mg', '1 tableta cada 8 horas', '3 dias';
SELECT CITA.folio_cita, CITA.estatus FROM CITA WHERE CITA.folio_cita = @folio;
ROLLBACK TRAN;
GO

--No acudio en una cita pagada de ayer
BEGIN TRAN;
DECLARE @folio INT;
DISABLE TRIGGER TR_CITA_AGENDAR ON CITA;
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, fecha_registro, costo, linea_pago)
VALUES (2, 3, DATEADD(DAY, -1, CAST(GETDATE() AS DATE)), '07:00', DATEADD(DAY, -3, GETDATE()), 900, 'LPPRUEBA0203');
SET @folio = SCOPE_IDENTITY();
ENABLE TRIGGER TR_CITA_AGENDAR ON CITA;
INSERT INTO PAGO_CITA (folio_cita, monto, fecha_pago, metodo_pago) VALUES (@folio, 900, DATEADD(HOUR, 1, DATEADD(DAY, -3, GETDATE())), 'Tarjeta');
EXEC sp_MarcarNoAcudio @folio;
SELECT CITA.folio_cita, CITA.estatus FROM CITA WHERE CITA.folio_cita = @folio;
ROLLBACK TRAN;
GO

--Venta a publico en general, devolucion y surtido
BEGIN TRAN;
DECLARE @ticket INT;
EXEC sp_CrearTicket 2, NULL, 'Cliente de prueba', 'Efectivo';
SET @ticket = (SELECT MAX(TICKET.id_ticket) FROM TICKET);
EXEC sp_AgregarServicioTicket @ticket, 1, 1;
EXEC sp_AgregarMedicamentoTicket @ticket, 1, 2;
EXEC sp_DevolverMedicamento @ticket, 1;
EXEC sp_SurtirMedicamento 15, 20;
ROLLBACK TRAN;
GO

--Citas atendidas y pendientes por atender de un medico por su nombre
EXEC sp_CitasMedico 'Alejandro García Ruiz';
GO

--Recetas de un medico por su nombre y por su cedula
EXEC sp_RecetasMedico 'Alejandro García';
EXEC sp_RecetasMedico '10258324';
GO

--Historial de citas de un paciente en la bitacora por su id y por su nombre
EXEC sp_HistorialCitasPaciente @id_paciente = 1;
EXEC sp_HistorialCitasPaciente @nombre = 'María Fernanda López Ruiz';
GO

--El paciente ve sus citas por su id y por su nombre
EXEC sp_CitasPaciente @id_paciente = 1;
EXEC sp_CitasPaciente @nombre = 'María Fernanda López Ruiz';
GO

--Emitir el ticket 1 con su total a pagar
EXEC sp_EmitirTicket 1;
GO
