--Proyecto final Bases de Datos: SGBD Hospital
--Script 03: funciones (se corre despues de los datos y antes de las vistas y los triggers)
--Las funciones que usan vistas (fn_TotalPagadoPaciente y fn_MedicamentosBajoMinimo) van en el script de vistas

USE HospitalDB;
GO

--1. Edad del paciente a una fecha (resta 1 si todavia no cumple años en esa fecha)
CREATE FUNCTION fn_EdadPaciente (@id_paciente INT, @fecha DATE)
RETURNS INT
AS
BEGIN
DECLARE @nacimiento DATE, @edad INT;
SELECT @nacimiento = fecha_nacimiento FROM PACIENTE WHERE id_paciente = @id_paciente;
IF @nacimiento IS NULL
RETURN NULL;
SET @edad = DATEDIFF(YEAR, @nacimiento, @fecha);
IF DATEADD(YEAR, @edad, @nacimiento) > @fecha
SET @edad = @edad - 1;
RETURN @edad;
END
GO

--2. Porcentaje de reembolso si la cita se cancela ahorita (0, 50 o 100)
--Regresa NULL si la cita no existe o ya no se puede cancelar (no esta pendiente o ya paso su hora)
--Sin pago: 0; doctor: 100; sistema (falta de pago): 0
--Paciente: 48 h o mas antes de la cita = 100, entre 24 y 48 h = 50, menos de 24 h = 0
CREATE FUNCTION fn_PorcentajeReembolso (@folio_cita INT, @solicitada_por VARCHAR(15))
RETURNS INT
AS
BEGIN
DECLARE @estatus VARCHAR(30), @fecha_hora DATETIME, @minutos INT;
SELECT @estatus = estatus, @fecha_hora = CAST(fecha_cita AS DATETIME) + CAST(hora_cita AS DATETIME)
FROM CITA
WHERE folio_cita = @folio_cita;
IF @estatus IS NULL
RETURN NULL;
IF @estatus NOT IN ('Agendada pendiente de pago', 'Pagada pendiente por atender') OR @fecha_hora <= GETDATE()
RETURN NULL;
IF NOT EXISTS (SELECT 1 FROM PAGO_CITA WHERE folio_cita = @folio_cita)
RETURN 0;
IF @solicitada_por = 'Doctor'
RETURN 100;
IF @solicitada_por = 'Sistema'
RETURN 0;
SET @minutos = DATEDIFF(MINUTE, GETDATE(), @fecha_hora);
IF @minutos >= 2880
RETURN 100;
IF @minutos >= 1440
RETURN 50;
RETURN 0;
END
GO

--3. Monto en dinero que se le devuelve al paciente: lo pagado en PAGO_CITA por el porcentaje
CREATE FUNCTION fn_MontoReembolso (@folio_cita INT, @solicitada_por VARCHAR(15))
RETURNS DECIMAL(10,2)
AS
BEGIN
DECLARE @pagado DECIMAL(10,2), @porcentaje INT;
SELECT @pagado = monto FROM PAGO_CITA WHERE folio_cita = @folio_cita;
IF @pagado IS NULL
RETURN 0;
SET @porcentaje = dbo.fn_PorcentajeReembolso(@folio_cita, @solicitada_por);
RETURN @pagado * ISNULL(@porcentaje, 0) / 100;
END
GO

--4. Indica si un doctor puede atender en una fecha y hora (1 disponible, 0 no)
--Revisa que este activo, que la cita de 30 minutos quepa en su jornada y que no tenga otra cita a esa hora
CREATE FUNCTION fn_DoctorDisponible (@num_doctor INT, @fecha DATE, @hora TIME)
RETURNS BIT
AS
BEGIN
DECLARE @entrada TIME, @salida TIME;
SELECT @entrada = DOCTOR.hora_entrada, @salida = DOCTOR.hora_salida
FROM DOCTOR
JOIN EMPLEADO ON EMPLEADO.num_empleado = DOCTOR.num_empleado
JOIN USUARIO ON USUARIO.id_usuario = EMPLEADO.id_usuario
WHERE DOCTOR.num_empleado = @num_doctor AND USUARIO.activo = 1;
IF @entrada IS NULL
RETURN 0;
IF @hora < @entrada OR DATEADD(MINUTE, 30, @hora) > @salida
RETURN 0;
IF EXISTS (SELECT 1 FROM CITA
WHERE num_empleado_doctor = @num_doctor AND fecha_cita = @fecha AND hora_cita = @hora
AND estatus IN ('Agendada pendiente de pago', 'Pagada pendiente por atender'))
RETURN 0;
RETURN 1;
END
GO

--5. Subtotal de servicios de un ticket: suma de cantidad por precio de cada servicio
CREATE FUNCTION fn_SubtotalServicios (@id_ticket INT)
RETURNS DECIMAL(10,2)
AS
BEGIN
DECLARE @subtotal DECIMAL(10,2);
SELECT @subtotal = SUM(cantidad * precio_unitario) FROM PAGO_SERVICIO WHERE id_ticket = @id_ticket;
RETURN ISNULL(@subtotal, 0);
END
GO

--6. Subtotal de medicamentos de un ticket: suma de cantidad por precio de cada medicamento
CREATE FUNCTION fn_SubtotalMedicamentos (@id_ticket INT)
RETURNS DECIMAL(10,2)
AS
BEGIN
DECLARE @subtotal DECIMAL(10,2);
SELECT @subtotal = SUM(cantidad * precio_unitario) FROM PAGO_MEDICAMENTO WHERE id_ticket = @id_ticket;
RETURN ISNULL(@subtotal, 0);
END
GO

--7. Total del ticket: primero los subtotales y despues la suma
CREATE FUNCTION fn_TotalTicket (@id_ticket INT)
RETURNS DECIMAL(10,2)
AS
BEGIN
RETURN dbo.fn_SubtotalServicios(@id_ticket) + dbo.fn_SubtotalMedicamentos(@id_ticket);
END
GO

--8. Subtotal del ticket de la cita: lo que se pago por la cita
CREATE FUNCTION fn_SubtotalCita (@folio_cita INT)
RETURNS DECIMAL(10,2)
AS
BEGIN
DECLARE @pagado DECIMAL(10,2);
SELECT @pagado = monto FROM PAGO_CITA WHERE folio_cita = @folio_cita;
RETURN ISNULL(@pagado, 0);
END
GO

--9. Total del ticket de la cita: lo pagado menos lo devuelto si se cancelo
CREATE FUNCTION fn_TotalCita (@folio_cita INT)
RETURNS DECIMAL(10,2)
AS
BEGIN
DECLARE @devuelto DECIMAL(10,2);
SELECT @devuelto = monto_devuelto FROM CANCELACION WHERE folio_cita = @folio_cita AND estado = 'Aprobada';
RETURN dbo.fn_SubtotalCita(@folio_cita) - ISNULL(@devuelto, 0);
END
GO

--10. Nombre real de quien hizo un movimiento en la bitacora (en lugar del login)
CREATE FUNCTION fn_NombreMovimiento (@usuario VARCHAR(50), @id_paciente INT, @id_doctor INT)
RETURNS VARCHAR(190)
AS
BEGIN
DECLARE @nombre VARCHAR(190);
IF @usuario = 'login_paciente'
SELECT @nombre = nombre + ' ' + ap_paterno FROM PACIENTE WHERE id_paciente = @id_paciente;
ELSE IF @usuario = 'login_doctor'
SELECT @nombre = nombre + ' ' + ap_paterno FROM EMPLEADO WHERE num_empleado = @id_doctor;
ELSE IF @usuario = 'login_recepcionista'
SELECT TOP 1 @nombre = EMPLEADO.nombre + ' ' + EMPLEADO.ap_paterno
FROM EMPLEADO
JOIN USUARIO ON USUARIO.id_usuario = EMPLEADO.id_usuario
WHERE USUARIO.rol = 'Recepcionista' AND USUARIO.activo = 1;
ELSE IF @usuario = 'login_admin'
SET @nombre = 'Administrador';
RETURN ISNULL(@nombre, @usuario);
END
GO

--11. Agenda de un doctor en un dia: solo las citas pagadas pendientes por atender
--Es una funcion de tabla: se usa en el FROM como si fuera una tabla
CREATE FUNCTION fn_AgendaDoctor (@num_doctor INT, @fecha DATE)
RETURNS TABLE
AS
RETURN (
SELECT CITA.folio_cita,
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
WHERE CITA.num_empleado_doctor = @num_doctor
AND CITA.fecha_cita = @fecha
AND CITA.estatus = 'Pagada pendiente por atender'
);
GO
