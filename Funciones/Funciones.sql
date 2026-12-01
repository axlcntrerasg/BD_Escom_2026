--Proyecto final Bases de Datos: SGBD Hospital
--Script 10: funciones

USE HospitalDB;
GO

--1. Edad exacta de un paciente a la fecha de hoy
--Resta 1 si todavia no cumple años este año
CREATE FUNCTION fn_EdadPaciente (@id_paciente INT)
RETURNS INT
AS
BEGIN
DECLARE @nacimiento DATE, @edad INT;
SELECT @nacimiento = fecha_nacimiento FROM PACIENTE WHERE id_paciente = @id_paciente;
SET @edad = DATEDIFF(YEAR, @nacimiento, GETDATE());
IF DATEADD(YEAR, @edad, @nacimiento) > CAST(GETDATE() AS DATE)
SET @edad = @edad - 1;
RETURN @edad;
END
GO

--2. Porcentaje de reembolso si el paciente cancelara la cita en este momento
--48 h o mas: 100, entre 24 y 48 h: 50, menos de 24 h: 0
--Si la cita no esta pagada regresa 0 (no hay nada que devolver)
--Si la cita ya no se puede cancelar regresa NULL
CREATE FUNCTION fn_PorcentajeReembolso (@folio_cita INT)
RETURNS INT
AS
BEGIN
DECLARE @estatus VARCHAR(30), @fecha_hora DATETIME, @minutos INT;
SELECT @estatus = estatus, @fecha_hora = CAST(fecha_cita AS DATETIME) + CAST(hora_cita AS DATETIME)
FROM CITA
WHERE folio_cita = @folio_cita;
--La cita no existe
IF @estatus IS NULL
RETURN NULL;
IF @estatus NOT IN ('Agendada pendiente de pago', 'Pagada pendiente por atender') OR @fecha_hora <= GETDATE()
RETURN NULL;
IF @estatus = 'Agendada pendiente de pago'
RETURN 0;
SET @minutos = DATEDIFF(MINUTE, GETDATE(), @fecha_hora);
IF @minutos >= 2880
RETURN 100;
IF @minutos >= 1440
RETURN 50;
RETURN 0;
END
GO

--3. Indica si un doctor puede atender en una fecha y hora (1 = disponible, 0 = no)
--Revisa que este activo, que la hora este dentro de su jornada (citas de 30 minutos)
--y que no tenga otra cita pendiente a esa hora
CREATE FUNCTION fn_DoctorDisponible (@num_doctor INT, @fecha DATE, @hora TIME)
RETURNS BIT
AS
BEGIN
DECLARE @entrada TIME, @salida TIME;
SELECT @entrada = DOCTOR.hora_entrada, @salida = DOCTOR.hora_salida
FROM DOCTOR
JOIN EMPLEADO ON EMPLEADO.num_empleado = DOCTOR.num_empleado
WHERE DOCTOR.num_empleado = @num_doctor AND EMPLEADO.activo = 1;
--No existe o esta dado de baja
IF @entrada IS NULL
RETURN 0;
--Fuera de su jornada
IF @hora < @entrada OR DATEADD(MINUTE, 30, @hora) > @salida
RETURN 0;
--Ya tiene una cita pendiente a esa hora
IF EXISTS (SELECT 1 FROM CITA
WHERE num_empleado_doctor = @num_doctor AND fecha_cita = @fecha AND hora_cita = @hora
AND estatus IN ('Agendada pendiente de pago', 'Pagada pendiente por atender'))
RETURN 0;
RETURN 1;
END
GO

--4. Agenda de un doctor en un dia: regresa una tabla con sus citas
--Es una funcion de tabla: se usa en el FROM como si fuera una tabla
CREATE FUNCTION fn_AgendaDoctor (@num_doctor INT, @fecha DATE)
RETURNS TABLE
AS
RETURN (
SELECT CITA.folio_cita,
CITA.hora_cita,
PACIENTE.nombre,
PACIENTE.ap_paterno,
CONSULTORIO.numero AS consultorio,
CITA.estatus
FROM CITA
JOIN PACIENTE ON PACIENTE.id_paciente = CITA.id_paciente
JOIN CONSULTORIO ON CONSULTORIO.id_consultorio = CITA.id_consultorio
WHERE CITA.num_empleado_doctor = @num_doctor AND CITA.fecha_cita = @fecha
);
GO

--5. Total que ha pagado un paciente en citas (usa la vista V_CITAS_PACIENTE)
--Suma el costo de sus citas pagadas, atendidas o no acudio
CREATE FUNCTION fn_TotalPagadoPaciente (@id_paciente INT)
RETURNS DECIMAL(10,2)
AS
BEGIN
DECLARE @total DECIMAL(10,2);
SELECT @total = SUM(costo)
FROM V_CITAS_PACIENTE
WHERE id_paciente = @id_paciente
AND estatus IN ('Pagada pendiente por atender', 'Atendida', 'No acudio');
--Si no tiene citas pagadas, SUM da NULL: se regresa 0
RETURN ISNULL(@total, 0);
END
GO

--6. Medicamentos con menos piezas que el minimo indicado (usa la vista V_INVENTARIO)
--Es una funcion de tabla: se usa en el FROM como si fuera una tabla
CREATE FUNCTION fn_MedicamentosBajoMinimo (@minimo INT)
RETURNS TABLE
AS
RETURN
SELECT id_medicamento,
nombre,
presentacion,
stock,
estado_stock
FROM V_INVENTARIO
WHERE stock < @minimo;
GO
--Permisos: las funciones escalares necesitan EXECUTE y la de tabla SELECT
GRANT EXECUTE ON fn_EdadPaciente TO rol_doctor, rol_recepcionista;
GRANT EXECUTE ON fn_PorcentajeReembolso TO rol_paciente, rol_recepcionista;
GRANT EXECUTE ON fn_DoctorDisponible TO rol_paciente, rol_recepcionista;
GRANT SELECT ON fn_AgendaDoctor TO rol_doctor, rol_recepcionista;
GO

--EJEMPLOS DEL USO DE FUNCIONES


--Edad de la paciente 1
SELECT dbo.fn_EdadPaciente(1);

--Edad de todos los pacientes junto a su nombre
SELECT id_paciente, nombre, ap_paterno, dbo.fn_EdadPaciente(id_paciente)
FROM PACIENTE;

--Cuanto se le devolveria a cada cita pendiente si se cancelara ahora
SELECT folio_cita, estatus, costo, dbo.fn_PorcentajeReembolso(folio_cita)
FROM CITA
WHERE estatus IN ('Agendada pendiente de pago', 'Pagada pendiente por atender');

--¿El doctor 3 (Cardiologia, 7:00 a 14:00) puede atender en 5 dias a las 09:00? y a las 18:00?
DECLARE @f DATE = DATEADD(DAY, 5, CAST(GETDATE() AS DATE));
SELECT dbo.fn_DoctorDisponible(3, @f, '09:00'), dbo.fn_DoctorDisponible(3, @f, '18:00');

--Agenda del doctor 3 hoy
DECLARE @hoy DATE = CAST(GETDATE() AS DATE);
SELECT * FROM dbo.fn_AgendaDoctor(3, @hoy) ORDER BY hora_cita;
GO
