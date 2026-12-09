--Proyecto final Bases de Datos: SGBD Hospital
--Script 06: procedimientos almacenados (se corre despues de los triggers)

USE HospitalDB;
GO

--Inicia sesion
CREATE PROCEDURE sp_Login
@username VARCHAR(50),
@contrasena VARCHAR(50)
AS
BEGIN
SET NOCOUNT ON;
IF NOT EXISTS (SELECT 1 FROM USUARIO WHERE USUARIO.username = @username AND USUARIO.contrasena = @contrasena AND USUARIO.activo = 1)
BEGIN
RAISERROR('Usuario o contrasena incorrectos', 16, 1);
RETURN;
END
SELECT V_USUARIOS.id_usuario, V_USUARIOS.username, V_USUARIOS.rol, V_USUARIOS.id_paciente, V_USUARIOS.num_empleado, V_USUARIOS.nombre_completo
FROM V_USUARIOS
WHERE V_USUARIOS.username = @username;
END
GO

--Registra un paciente
CREATE PROCEDURE sp_RegistrarPaciente
@username VARCHAR(50),
@contrasena VARCHAR(50),
@nombre VARCHAR(60),
@ap_paterno VARCHAR(60),
@ap_materno VARCHAR(60),
@curp CHAR(18),
@fecha_nacimiento DATE,
@sexo CHAR(1),
@tipo_sangre VARCHAR(3),
@telefono CHAR(10),
@correo VARCHAR(100)
AS
BEGIN
SET NOCOUNT ON;
DECLARE @id_usuario INT;
BEGIN TRY
BEGIN TRANSACTION;
INSERT INTO USUARIO (username, contrasena, rol) VALUES (@username, @contrasena, 'Paciente');
SET @id_usuario = SCOPE_IDENTITY();
INSERT INTO PACIENTE (id_usuario, nombre, ap_paterno, ap_materno, curp, fecha_nacimiento, sexo, tipo_sangre, telefono, correo)
VALUES (@id_usuario, @nombre, @ap_paterno, @ap_materno, @curp, @fecha_nacimiento, @sexo, @tipo_sangre, @telefono, @correo);
COMMIT TRANSACTION;
SELECT * FROM V_DATOS_PACIENTE WHERE V_DATOS_PACIENTE.id_paciente = SCOPE_IDENTITY();
END TRY
BEGIN CATCH
IF @@TRANCOUNT > 0
ROLLBACK TRANSACTION;
DECLARE @error VARCHAR(4000);
SET @error = ERROR_MESSAGE();
RAISERROR(@error, 16, 1);
END CATCH
END
GO

--Da de alta un empleado (si es doctor guarda sus datos de doctor)
CREATE PROCEDURE sp_AltaEmpleado
@username VARCHAR(50),
@contrasena VARCHAR(50),
@rol VARCHAR(15),
@nombre VARCHAR(60),
@ap_paterno VARCHAR(60),
@ap_materno VARCHAR(60),
@curp CHAR(18),
@telefono CHAR(10),
@correo VARCHAR(100),
@cedula VARCHAR(8) = NULL,
@id_especialidad INT = NULL,
@id_consultorio INT = NULL,
@hora_entrada TIME = NULL,
@hora_salida TIME = NULL
AS
BEGIN
SET NOCOUNT ON;
DECLARE @id_usuario INT, @num_empleado INT;
BEGIN TRY
BEGIN TRANSACTION;
IF @rol NOT IN ('Recepcionista', 'Farmaceutico', 'Doctor')
RAISERROR('El rol del empleado debe ser Recepcionista, Farmaceutico o Doctor', 16, 1);
IF @rol = 'Doctor' AND (@cedula IS NULL OR @id_especialidad IS NULL OR @id_consultorio IS NULL OR @hora_entrada IS NULL OR @hora_salida IS NULL)
RAISERROR('Para un doctor se necesita cedula, especialidad, consultorio y horario', 16, 1);
INSERT INTO USUARIO (username, contrasena, rol) VALUES (@username, @contrasena, @rol);
SET @id_usuario = SCOPE_IDENTITY();
INSERT INTO EMPLEADO (id_usuario, nombre, ap_paterno, ap_materno, curp, telefono, correo)
VALUES (@id_usuario, @nombre, @ap_paterno, @ap_materno, @curp, @telefono, @correo);
SET @num_empleado = SCOPE_IDENTITY();
IF @rol = 'Doctor'
INSERT INTO DOCTOR (num_empleado, cedula_profesional, id_especialidad, id_consultorio, hora_entrada, hora_salida)
VALUES (@num_empleado, @cedula, @id_especialidad, @id_consultorio, @hora_entrada, @hora_salida);
COMMIT TRANSACTION;
SELECT * FROM V_USUARIOS WHERE V_USUARIOS.id_usuario = @id_usuario;
END TRY
BEGIN CATCH
IF @@TRANCOUNT > 0
ROLLBACK TRANSACTION;
DECLARE @error VARCHAR(4000);
SET @error = ERROR_MESSAGE();
RAISERROR(@error, 16, 1);
END CATCH
END
GO

--Da de baja un usuario
CREATE PROCEDURE sp_BajaUsuario
@id_usuario INT
AS
BEGIN
SET NOCOUNT ON;
BEGIN TRY
BEGIN TRANSACTION;
IF NOT EXISTS (SELECT 1 FROM USUARIO WHERE USUARIO.id_usuario = @id_usuario)
RAISERROR('El usuario no existe', 16, 1);
IF EXISTS (SELECT 1 FROM CITA
JOIN EMPLEADO ON EMPLEADO.num_empleado = CITA.num_empleado_doctor
WHERE EMPLEADO.id_usuario = @id_usuario AND CITA.estatus IN ('Agendada pendiente de pago', 'Pagada pendiente por atender'))
RAISERROR('El doctor tiene citas pendientes, primero se cancelan', 16, 1);
IF EXISTS (SELECT 1 FROM CITA
JOIN PACIENTE ON PACIENTE.id_paciente = CITA.id_paciente
WHERE PACIENTE.id_usuario = @id_usuario AND CITA.estatus IN ('Agendada pendiente de pago', 'Pagada pendiente por atender'))
RAISERROR('El paciente tiene citas pendientes, primero se cancelan', 16, 1);
UPDATE USUARIO SET activo = 0 WHERE USUARIO.id_usuario = @id_usuario;
COMMIT TRANSACTION;
END TRY
BEGIN CATCH
IF @@TRANCOUNT > 0
ROLLBACK TRANSACTION;
DECLARE @error VARCHAR(4000);
SET @error = ERROR_MESSAGE();
RAISERROR(@error, 16, 1);
END CATCH
END
GO

--Agenda una cita
CREATE PROCEDURE sp_AgendarCita
@id_paciente INT,
@num_doctor INT,
@fecha DATE,
@hora TIME
AS
BEGIN
SET NOCOUNT ON;
DECLARE @costo DECIMAL(10,2), @linea VARCHAR(20), @folio INT;
BEGIN TRY
BEGIN TRANSACTION;
SELECT @costo = ESPECIALIDAD.costo_consulta
FROM DOCTOR
JOIN ESPECIALIDAD ON ESPECIALIDAD.id_especialidad = DOCTOR.id_especialidad
WHERE DOCTOR.num_empleado = @num_doctor;
IF @costo IS NULL
RAISERROR('El doctor no existe', 16, 1);
--Linea de pago
SET @linea = 'LP' + CONVERT(VARCHAR(8), GETDATE(), 112) + REPLACE(CONVERT(VARCHAR(8), GETDATE(), 108), ':', '')
+ RIGHT('0000' + CAST(@id_paciente AS VARCHAR(10)), 4);
INSERT INTO CITA (id_paciente, num_empleado_doctor, fecha_cita, hora_cita, costo, linea_pago)
VALUES (@id_paciente, @num_doctor, @fecha, @hora, @costo, @linea);
SET @folio = SCOPE_IDENTITY();
COMMIT TRANSACTION;
SELECT * FROM V_COMPROBANTE_CITA WHERE V_COMPROBANTE_CITA.folio_cita = @folio;
END TRY
BEGIN CATCH
IF @@TRANCOUNT > 0
ROLLBACK TRANSACTION;
DECLARE @error VARCHAR(4000);
SET @error = ERROR_MESSAGE();
RAISERROR(@error, 16, 1);
END CATCH
END
GO

--Paga una cita
CREATE PROCEDURE sp_PagarCita
@folio_cita INT,
@metodo_pago VARCHAR(15)
AS
BEGIN
SET NOCOUNT ON;
DECLARE @costo DECIMAL(10,2);
BEGIN TRY
BEGIN TRANSACTION;
SELECT @costo = CITA.costo FROM CITA WHERE CITA.folio_cita = @folio_cita;
IF @costo IS NULL
RAISERROR('La cita no existe', 16, 1);
INSERT INTO PAGO_CITA (folio_cita, monto, metodo_pago) VALUES (@folio_cita, @costo, @metodo_pago);
COMMIT TRANSACTION;
SELECT * FROM V_TICKETS_CITA WHERE V_TICKETS_CITA.folio_cita = @folio_cita;
END TRY
BEGIN CATCH
IF @@TRANCOUNT > 0
ROLLBACK TRANSACTION;
DECLARE @error VARCHAR(4000);
SET @error = ERROR_MESSAGE();
RAISERROR(@error, 16, 1);
END CATCH
END
GO

--El paciente cancela su cita
CREATE PROCEDURE sp_CancelarCitaPaciente
@folio_cita INT,
@id_paciente INT,
@motivo VARCHAR(250)
AS
BEGIN
SET NOCOUNT ON;
BEGIN TRY
BEGIN TRANSACTION;
IF NOT EXISTS (SELECT 1 FROM CITA WHERE CITA.folio_cita = @folio_cita AND CITA.id_paciente = @id_paciente)
RAISERROR('La cita no es del paciente', 16, 1);
INSERT INTO CANCELACION (folio_cita, solicitada_por, motivo) VALUES (@folio_cita, 'Paciente', @motivo);
COMMIT TRANSACTION;
SELECT * FROM V_CANCELACIONES WHERE V_CANCELACIONES.folio_cita = @folio_cita AND V_CANCELACIONES.estado = 'Aprobada';
END TRY
BEGIN CATCH
IF @@TRANCOUNT > 0
ROLLBACK TRANSACTION;
DECLARE @error VARCHAR(4000);
SET @error = ERROR_MESSAGE();
RAISERROR(@error, 16, 1);
END CATCH
END
GO

--El doctor pide cancelar una cita
CREATE PROCEDURE sp_SolicitarCancelacionDoctor
@folio_cita INT,
@num_doctor INT,
@motivo VARCHAR(250)
AS
BEGIN
SET NOCOUNT ON;
BEGIN TRY
BEGIN TRANSACTION;
IF NOT EXISTS (SELECT 1 FROM CITA WHERE CITA.folio_cita = @folio_cita AND CITA.num_empleado_doctor = @num_doctor)
RAISERROR('La cita no es del doctor', 16, 1);
INSERT INTO CANCELACION (folio_cita, solicitada_por, motivo, estado) VALUES (@folio_cita, 'Doctor', @motivo, 'Pendiente');
COMMIT TRANSACTION;
SELECT * FROM V_CANCELACIONES WHERE V_CANCELACIONES.folio_cita = @folio_cita AND V_CANCELACIONES.estado = 'Pendiente';
END TRY
BEGIN CATCH
IF @@TRANCOUNT > 0
ROLLBACK TRANSACTION;
DECLARE @error VARCHAR(4000);
SET @error = ERROR_MESSAGE();
RAISERROR(@error, 16, 1);
END CATCH
END
GO

--La recepcionista aprueba o rechaza la cancelacion del doctor
CREATE PROCEDURE sp_ResolverCancelacion
@id_cancelacion INT,
@num_recepcionista INT,
@aprobar BIT
AS
BEGIN
SET NOCOUNT ON;
BEGIN TRY
BEGIN TRANSACTION;
IF NOT EXISTS (SELECT 1 FROM CANCELACION WHERE CANCELACION.id_cancelacion = @id_cancelacion)
RAISERROR('La cancelacion no existe', 16, 1);
UPDATE CANCELACION
SET estado = CASE WHEN @aprobar = 1 THEN 'Aprobada' ELSE 'Rechazada' END,
aprobada_por = @num_recepcionista
WHERE CANCELACION.id_cancelacion = @id_cancelacion;
COMMIT TRANSACTION;
SELECT * FROM V_CANCELACIONES WHERE V_CANCELACIONES.id_cancelacion = @id_cancelacion;
END TRY
BEGIN CATCH
IF @@TRANCOUNT > 0
ROLLBACK TRANSACTION;
DECLARE @error VARCHAR(4000);
SET @error = ERROR_MESSAGE();
RAISERROR(@error, 16, 1);
END CATCH
END
GO

--Cancela las citas que no se pagaron en 8 horas
CREATE PROCEDURE sp_CancelarFaltaPago
AS
BEGIN
SET NOCOUNT ON;
DECLARE @canceladas INT;
BEGIN TRY
BEGIN TRANSACTION;
INSERT INTO CANCELACION (folio_cita, solicitada_por, motivo)
SELECT CITA.folio_cita, 'Sistema', 'No se pago en 8 horas'
FROM CITA
WHERE CITA.estatus = 'Agendada pendiente de pago'
AND DATEADD(HOUR, 8, CITA.fecha_registro) <= GETDATE()
AND CAST(CITA.fecha_cita AS DATETIME) + CAST(CITA.hora_cita AS DATETIME) > GETDATE();
SET @canceladas = @@ROWCOUNT;
COMMIT TRANSACTION;
SELECT @canceladas AS citas_canceladas;
END TRY
BEGIN CATCH
IF @@TRANCOUNT > 0
ROLLBACK TRANSACTION;
DECLARE @error VARCHAR(4000);
SET @error = ERROR_MESSAGE();
RAISERROR(@error, 16, 1);
END CATCH
END
GO

--Marca que el paciente no llego
CREATE PROCEDURE sp_MarcarNoAcudio
@folio_cita INT
AS
BEGIN
SET NOCOUNT ON;
BEGIN TRY
BEGIN TRANSACTION;
IF NOT EXISTS (SELECT 1 FROM CITA WHERE CITA.folio_cita = @folio_cita)
RAISERROR('La cita no existe', 16, 1);
UPDATE CITA SET estatus = 'No acudio' WHERE CITA.folio_cita = @folio_cita;
COMMIT TRANSACTION;
END TRY
BEGIN CATCH
IF @@TRANCOUNT > 0
ROLLBACK TRANSACTION;
DECLARE @error VARCHAR(4000);
SET @error = ERROR_MESSAGE();
RAISERROR(@error, 16, 1);
END CATCH
END
GO

--Registra el historial medico
CREATE PROCEDURE sp_RegistrarHistorial
@id_paciente INT,
@peso DECIMAL(5,2),
@estatura DECIMAL(3,2),
@presion VARCHAR(7),
@temperatura DECIMAL(4,1),
@alergias VARCHAR(500),
@padecimientos_previos VARCHAR(500),
@observaciones VARCHAR(500)
AS
BEGIN
SET NOCOUNT ON;
DECLARE @id_historial INT;
BEGIN TRY
BEGIN TRANSACTION;
INSERT INTO HISTORIAL_MEDICO (id_paciente, peso, estatura, presion, temperatura, alergias, padecimientos_previos, observaciones)
VALUES (@id_paciente, @peso, @estatura, @presion, @temperatura, @alergias, @padecimientos_previos, @observaciones);
SET @id_historial = SCOPE_IDENTITY();
COMMIT TRANSACTION;
SELECT * FROM V_HISTORIAL_MEDICO WHERE V_HISTORIAL_MEDICO.id_historial = @id_historial;
END TRY
BEGIN CATCH
IF @@TRANCOUNT > 0
ROLLBACK TRANSACTION;
DECLARE @error VARCHAR(4000);
SET @error = ERROR_MESSAGE();
RAISERROR(@error, 16, 1);
END CATCH
END
GO

--Genera la receta
CREATE PROCEDURE sp_GenerarReceta
@folio_cita INT,
@num_doctor INT,
@diagnostico VARCHAR(500),
@tratamiento VARCHAR(500),
@observaciones VARCHAR(500)
AS
BEGIN
SET NOCOUNT ON;
DECLARE @folio_receta INT;
BEGIN TRY
BEGIN TRANSACTION;
IF NOT EXISTS (SELECT 1 FROM CITA WHERE CITA.folio_cita = @folio_cita AND CITA.num_empleado_doctor = @num_doctor)
RAISERROR('La cita no es del doctor', 16, 1);
INSERT INTO RECETA (folio_cita, diagnostico, tratamiento, observaciones)
VALUES (@folio_cita, @diagnostico, @tratamiento, @observaciones);
SET @folio_receta = SCOPE_IDENTITY();
COMMIT TRANSACTION;
SELECT * FROM V_RECETA WHERE V_RECETA.folio_receta = @folio_receta;
END TRY
BEGIN CATCH
IF @@TRANCOUNT > 0
ROLLBACK TRANSACTION;
DECLARE @error VARCHAR(4000);
SET @error = ERROR_MESSAGE();
RAISERROR(@error, 16, 1);
END CATCH
END
GO

--Agrega un medicamento a la receta
CREATE PROCEDURE sp_AgregarMedicamentoReceta
@folio_receta INT,
@medicamento VARCHAR(100),
@dosis VARCHAR(150),
@duracion VARCHAR(50)
AS
BEGIN
SET NOCOUNT ON;
BEGIN TRY
BEGIN TRANSACTION;
IF NOT EXISTS (SELECT 1 FROM RECETA WHERE RECETA.folio_receta = @folio_receta)
RAISERROR('La receta no existe', 16, 1);
IF EXISTS (SELECT 1 FROM RECETA WHERE RECETA.folio_receta = @folio_receta AND CAST(RECETA.fecha AS DATE) <> CAST(GETDATE() AS DATE))
RAISERROR('Solo se agregan medicamentos el dia de la receta', 16, 1);
INSERT INTO RECETA_MEDICAMENTO (folio_receta, medicamento, dosis, duracion) VALUES (@folio_receta, @medicamento, @dosis, @duracion);
COMMIT TRANSACTION;
SELECT * FROM V_RECETA_MEDICAMENTOS WHERE V_RECETA_MEDICAMENTOS.folio_receta = @folio_receta;
END TRY
BEGIN CATCH
IF @@TRANCOUNT > 0
ROLLBACK TRANSACTION;
DECLARE @error VARCHAR(4000);
SET @error = ERROR_MESSAGE();
RAISERROR(@error, 16, 1);
END CATCH
END
GO

--Crea un ticket
CREATE PROCEDURE sp_CrearTicket
@num_empleado INT,
@id_paciente INT = NULL,
@nombre_cliente VARCHAR(120) = NULL,
@metodo_pago VARCHAR(15)
AS
BEGIN
SET NOCOUNT ON;
DECLARE @id_ticket INT;
BEGIN TRY
BEGIN TRANSACTION;
INSERT INTO TICKET (num_empleado, id_paciente, nombre_cliente, metodo_pago)
VALUES (@num_empleado, @id_paciente, @nombre_cliente, @metodo_pago);
SET @id_ticket = SCOPE_IDENTITY();
COMMIT TRANSACTION;
SELECT * FROM V_TICKETS WHERE V_TICKETS.id_ticket = @id_ticket;
END TRY
BEGIN CATCH
IF @@TRANCOUNT > 0
ROLLBACK TRANSACTION;
DECLARE @error VARCHAR(4000);
SET @error = ERROR_MESSAGE();
RAISERROR(@error, 16, 1);
END CATCH
END
GO

--Agrega un servicio al ticket
CREATE PROCEDURE sp_AgregarServicioTicket
@id_ticket INT,
@id_servicio INT,
@cantidad INT
AS
BEGIN
SET NOCOUNT ON;
DECLARE @precio DECIMAL(10,2);
BEGIN TRY
BEGIN TRANSACTION;
SELECT @precio = SERVICIO.precio FROM SERVICIO WHERE SERVICIO.id_servicio = @id_servicio;
IF @precio IS NULL
RAISERROR('El servicio no existe', 16, 1);
INSERT INTO PAGO_SERVICIO (id_ticket, id_servicio, cantidad, precio_unitario) VALUES (@id_ticket, @id_servicio, @cantidad, @precio);
COMMIT TRANSACTION;
SELECT * FROM V_TICKET_DETALLE WHERE V_TICKET_DETALLE.id_ticket = @id_ticket;
SELECT * FROM V_TICKETS WHERE V_TICKETS.id_ticket = @id_ticket;
END TRY
BEGIN CATCH
IF @@TRANCOUNT > 0
ROLLBACK TRANSACTION;
DECLARE @error VARCHAR(4000);
SET @error = ERROR_MESSAGE();
RAISERROR(@error, 16, 1);
END CATCH
END
GO

--Agrega un medicamento al ticket
CREATE PROCEDURE sp_AgregarMedicamentoTicket
@id_ticket INT,
@id_medicamento INT,
@cantidad INT
AS
BEGIN
SET NOCOUNT ON;
DECLARE @precio DECIMAL(10,2);
BEGIN TRY
BEGIN TRANSACTION;
SELECT @precio = MEDICAMENTO.precio FROM MEDICAMENTO WHERE MEDICAMENTO.id_medicamento = @id_medicamento;
IF @precio IS NULL
RAISERROR('El medicamento no existe', 16, 1);
INSERT INTO PAGO_MEDICAMENTO (id_ticket, id_medicamento, cantidad, precio_unitario) VALUES (@id_ticket, @id_medicamento, @cantidad, @precio);
COMMIT TRANSACTION;
SELECT * FROM V_TICKET_DETALLE WHERE V_TICKET_DETALLE.id_ticket = @id_ticket;
SELECT * FROM V_TICKETS WHERE V_TICKETS.id_ticket = @id_ticket;
END TRY
BEGIN CATCH
IF @@TRANCOUNT > 0
ROLLBACK TRANSACTION;
DECLARE @error VARCHAR(4000);
SET @error = ERROR_MESSAGE();
RAISERROR(@error, 16, 1);
END CATCH
END
GO

--Devuelve un medicamento del ticket
CREATE PROCEDURE sp_DevolverMedicamento
@id_ticket INT,
@id_medicamento INT
AS
BEGIN
SET NOCOUNT ON;
BEGIN TRY
BEGIN TRANSACTION;
IF NOT EXISTS (SELECT 1 FROM PAGO_MEDICAMENTO WHERE PAGO_MEDICAMENTO.id_ticket = @id_ticket AND PAGO_MEDICAMENTO.id_medicamento = @id_medicamento)
RAISERROR('El medicamento no esta en el ticket', 16, 1);
DELETE FROM PAGO_MEDICAMENTO WHERE PAGO_MEDICAMENTO.id_ticket = @id_ticket AND PAGO_MEDICAMENTO.id_medicamento = @id_medicamento;
COMMIT TRANSACTION;
SELECT * FROM V_TICKETS WHERE V_TICKETS.id_ticket = @id_ticket;
END TRY
BEGIN CATCH
IF @@TRANCOUNT > 0
ROLLBACK TRANSACTION;
DECLARE @error VARCHAR(4000);
SET @error = ERROR_MESSAGE();
RAISERROR(@error, 16, 1);
END CATCH
END
GO

--Surte el inventario
CREATE PROCEDURE sp_SurtirMedicamento
@id_medicamento INT,
@cantidad INT
AS
BEGIN
SET NOCOUNT ON;
BEGIN TRY
BEGIN TRANSACTION;
IF @cantidad <= 0
RAISERROR('La cantidad debe ser mayor a 0', 16, 1);
IF NOT EXISTS (SELECT 1 FROM MEDICAMENTO WHERE MEDICAMENTO.id_medicamento = @id_medicamento)
RAISERROR('El medicamento no existe', 16, 1);
UPDATE MEDICAMENTO SET stock = stock + @cantidad WHERE MEDICAMENTO.id_medicamento = @id_medicamento;
COMMIT TRANSACTION;
SELECT * FROM V_INVENTARIO WHERE V_INVENTARIO.id_medicamento = @id_medicamento;
END TRY
BEGIN CATCH
IF @@TRANCOUNT > 0
ROLLBACK TRANSACTION;
DECLARE @error VARCHAR(4000);
SET @error = ERROR_MESSAGE();
RAISERROR(@error, 16, 1);
END CATCH
END
GO

--Citas atendidas y pendientes por atender de un medico (por su nombre completo)
CREATE PROCEDURE sp_CitasMedico
@nombre_doctor VARCHAR(190)
AS
BEGIN
SET NOCOUNT ON;
IF NOT EXISTS (SELECT 1 FROM V_DOCTORES WHERE V_DOCTORES.doctor LIKE '%' + @nombre_doctor + '%')
BEGIN
RAISERROR('No existe un doctor con ese nombre', 16, 1);
RETURN;
END
SELECT CITA.folio_cita,
CITA.fecha_cita,
CITA.hora_cita,
PACIENTE.nombre + ' ' + PACIENTE.ap_paterno + ' ' + ISNULL(PACIENTE.ap_materno, '') AS paciente,
V_DOCTORES.doctor,
V_DOCTORES.especialidad,
V_DOCTORES.consultorio,
CITA.estatus,
RECETA.folio_receta
FROM CITA
JOIN PACIENTE ON PACIENTE.id_paciente = CITA.id_paciente
JOIN V_DOCTORES ON V_DOCTORES.num_empleado = CITA.num_empleado_doctor
LEFT JOIN RECETA ON RECETA.folio_cita = CITA.folio_cita
WHERE V_DOCTORES.doctor LIKE '%' + @nombre_doctor + '%'
AND CITA.estatus IN ('Atendida', 'Pagada pendiente por atender')
ORDER BY CITA.fecha_cita, CITA.hora_cita;
END
GO

--Recetas emitidas por un medico (por su nombre completo o su cedula)
CREATE PROCEDURE sp_RecetasMedico
@dato VARCHAR(190)
AS
BEGIN
SET NOCOUNT ON;
IF NOT EXISTS (SELECT 1 FROM V_DOCTORES WHERE V_DOCTORES.doctor LIKE '%' + @dato + '%' OR V_DOCTORES.cedula_profesional = @dato)
BEGIN
RAISERROR('No existe un doctor con ese nombre o cedula', 16, 1);
RETURN;
END
SELECT V_RECETA.folio_receta AS num_receta,
V_RECETA.fecha,
V_RECETA.paciente,
V_RECETA.doctor,
V_RECETA.cedula_profesional,
V_RECETA.diagnostico,
V_RECETA_MEDICAMENTOS.medicamento,
V_RECETA_MEDICAMENTOS.dosis,
V_RECETA_MEDICAMENTOS.duracion,
V_RECETA.tratamiento,
V_RECETA.observaciones
FROM V_RECETA
LEFT JOIN V_RECETA_MEDICAMENTOS ON V_RECETA_MEDICAMENTOS.folio_receta = V_RECETA.folio_receta
WHERE V_RECETA.doctor LIKE '%' + @dato + '%' OR V_RECETA.cedula_profesional = @dato
ORDER BY V_RECETA.folio_receta;
END
GO

--Historial de las citas de un paciente en la bitacora con su diagnostico (por su id o su nombre completo)
--El diagnostico se toma de la receta aqui y no en la vista, porque la recepcionista consulta la bitacora pero no puede ver diagnosticos
CREATE PROCEDURE sp_HistorialCitasPaciente
@id_paciente INT = NULL,
@nombre VARCHAR(190) = NULL
AS
BEGIN
SET NOCOUNT ON;
IF @id_paciente IS NULL AND @nombre IS NULL
BEGIN
RAISERROR('Se necesita el id o el nombre del paciente', 16, 1);
RETURN;
END
SELECT V_BITACORA_CITAS.id_historial AS id_bitacora,
V_BITACORA_CITAS.fecha_mov,
V_BITACORA_CITAS.folio_cita,
V_BITACORA_CITAS.fecha_cita,
V_BITACORA_CITAS.estatus_cita,
V_BITACORA_CITAS.doctor,
V_BITACORA_CITAS.especialidad,
V_BITACORA_CITAS.costo,
V_BITACORA_CITAS.paciente,
RECETA.diagnostico
FROM V_BITACORA_CITAS
LEFT JOIN RECETA ON RECETA.folio_cita = V_BITACORA_CITAS.folio_cita
WHERE V_BITACORA_CITAS.id_paciente = @id_paciente
OR V_BITACORA_CITAS.paciente LIKE '%' + @nombre + '%'
ORDER BY V_BITACORA_CITAS.folio_cita, V_BITACORA_CITAS.fecha_mov;
END
GO

--El paciente ve todas sus citas y su estatus (por su id o su nombre completo)
CREATE PROCEDURE sp_CitasPaciente
@id_paciente INT = NULL,
@nombre VARCHAR(190) = NULL
AS
BEGIN
SET NOCOUNT ON;
IF @id_paciente IS NULL AND @nombre IS NULL
BEGIN
RAISERROR('Se necesita el id o el nombre del paciente', 16, 1);
RETURN;
END
SELECT V_CITAS_PACIENTE.folio_cita,
V_CITAS_PACIENTE.paciente,
V_CITAS_PACIENTE.fecha_cita,
V_CITAS_PACIENTE.hora_cita,
V_CITAS_PACIENTE.especialidad,
V_CITAS_PACIENTE.doctor,
V_CITAS_PACIENTE.consultorio,
V_CITAS_PACIENTE.costo,
V_CITAS_PACIENTE.estatus
FROM V_CITAS_PACIENTE
WHERE V_CITAS_PACIENTE.id_paciente = @id_paciente
OR V_CITAS_PACIENTE.paciente LIKE '%' + @nombre + '%'
ORDER BY V_CITAS_PACIENTE.fecha_cita DESC;
END
GO

--Emite el ticket: detalle de servicios y medicamentos y el total a pagar (usa la funcion fn_TotalTicket)
CREATE PROCEDURE sp_EmitirTicket
@id_ticket INT
AS
BEGIN
SET NOCOUNT ON;
IF NOT EXISTS (SELECT 1 FROM TICKET WHERE TICKET.id_ticket = @id_ticket)
BEGIN
RAISERROR('El ticket no existe', 16, 1);
RETURN;
END
SELECT * FROM V_TICKETS WHERE V_TICKETS.id_ticket = @id_ticket;
SELECT * FROM V_TICKET_DETALLE WHERE V_TICKET_DETALLE.id_ticket = @id_ticket;
SELECT dbo.fn_SubtotalServicios(@id_ticket) AS subtotal_servicios,
dbo.fn_SubtotalMedicamentos(@id_ticket) AS subtotal_medicamentos,
dbo.fn_TotalTicket(@id_ticket) AS total_a_pagar;
END
GO

--Marca como No acudio las citas pagadas cuyo dia ya paso (lo corre el sistema)
CREATE PROCEDURE sp_ActualizarNoAcudio
AS
BEGIN
SET NOCOUNT ON;
DECLARE @citas INT;
BEGIN TRY
BEGIN TRANSACTION;
UPDATE CITA
SET estatus = 'No acudio'
WHERE CITA.estatus = 'Pagada pendiente por atender'
AND CITA.fecha_cita < CAST(GETDATE() AS DATE);
SET @citas = @@ROWCOUNT;
COMMIT TRANSACTION;
SELECT @citas AS citas_no_acudio;
END TRY
BEGIN CATCH
IF @@TRANCOUNT > 0
ROLLBACK TRANSACTION;
DECLARE @error VARCHAR(4000);
SET @error = ERROR_MESSAGE();
RAISERROR(@error, 16, 1);
END CATCH
END
GO
