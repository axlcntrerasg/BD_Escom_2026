--Proyecto final Bases de Datos: SGBD Hospital
--Script 07: permisos (se corre despues de los procedimientos)
--Cada perfil entra con su login y solo usa las vistas, funciones y procedimientos de su rol

--LOGINS (nivel servidor, en master)
USE master;
GO

IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'login_admin')
CREATE LOGIN login_admin WITH PASSWORD = 'Admin2026!', DEFAULT_DATABASE = HospitalDB;
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'login_recepcionista')
CREATE LOGIN login_recepcionista WITH PASSWORD = 'Recep2026!', DEFAULT_DATABASE = HospitalDB;
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'login_doctor')
CREATE LOGIN login_doctor WITH PASSWORD = 'Doctor2026!', DEFAULT_DATABASE = HospitalDB;
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'login_farmaceutico')
CREATE LOGIN login_farmaceutico WITH PASSWORD = 'Farma2026!', DEFAULT_DATABASE = HospitalDB;
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'login_paciente')
CREATE LOGIN login_paciente WITH PASSWORD = 'Paciente2026!', DEFAULT_DATABASE = HospitalDB;
GO

--USUARIOS (nivel base de datos)
USE HospitalDB;
GO

CREATE USER usr_admin FOR LOGIN login_admin;
CREATE USER usr_recepcionista FOR LOGIN login_recepcionista;
CREATE USER usr_doctor FOR LOGIN login_doctor;
CREATE USER usr_farmaceutico FOR LOGIN login_farmaceutico;
CREATE USER usr_paciente FOR LOGIN login_paciente;
GO

--ROLES
CREATE ROLE rol_admin;
CREATE ROLE rol_recepcionista;
CREATE ROLE rol_doctor;
CREATE ROLE rol_farmaceutico;
CREATE ROLE rol_paciente;
GO

ALTER ROLE rol_admin ADD MEMBER usr_admin;
ALTER ROLE rol_recepcionista ADD MEMBER usr_recepcionista;
ALTER ROLE rol_doctor ADD MEMBER usr_doctor;
ALTER ROLE rol_farmaceutico ADD MEMBER usr_farmaceutico;
ALTER ROLE rol_paciente ADD MEMBER usr_paciente;
GO

--TODOS
--Todos inician sesion y ven doctores y especialidades
GRANT EXECUTE ON sp_Login TO rol_admin, rol_recepcionista, rol_doctor, rol_farmaceutico, rol_paciente;
GRANT SELECT ON V_DOCTORES TO rol_admin, rol_recepcionista, rol_doctor, rol_farmaceutico, rol_paciente;
GRANT SELECT ON V_ESPECIALIDADES TO rol_admin, rol_recepcionista, rol_doctor, rol_farmaceutico, rol_paciente;
GRANT EXECUTE ON fn_EdadPaciente TO rol_admin, rol_recepcionista, rol_doctor, rol_farmaceutico, rol_paciente;
GO

--La bitacora y el ticket de la cita nadie los modifica ni los borra
DENY UPDATE, DELETE ON BITACORA_HISTORIAL_CITA TO public;
DENY UPDATE, DELETE ON TICKET_CITA TO public;
GO

--ADMINISTRADOR
--Consulta todo y ejecuta todo
GRANT SELECT ON SCHEMA::dbo TO rol_admin;
GRANT EXECUTE ON SCHEMA::dbo TO rol_admin;
GO

--PACIENTE
--Sus datos, sus citas y su comprobante
GRANT SELECT ON V_DATOS_PACIENTE TO rol_paciente;
GRANT SELECT ON V_CITAS_PACIENTE TO rol_paciente;
GRANT SELECT ON V_COMPROBANTE_CITA TO rol_paciente;
GRANT EXECUTE ON fn_DoctorDisponible TO rol_paciente;
GRANT EXECUTE ON fn_PorcentajeReembolso TO rol_paciente;
GRANT EXECUTE ON fn_MontoReembolso TO rol_paciente;
GRANT EXECUTE ON fn_TotalPagadoPaciente TO rol_paciente;
GRANT EXECUTE ON sp_RegistrarPaciente TO rol_paciente;
GRANT EXECUTE ON sp_AgendarCita TO rol_paciente;
GRANT EXECUTE ON sp_PagarCita TO rol_paciente;
GRANT EXECUTE ON sp_CancelarCitaPaciente TO rol_paciente;
GRANT EXECUTE ON sp_CitasPaciente TO rol_paciente;
GO

--El paciente no ve recetas ni historial
DENY SELECT ON V_RECETA TO rol_paciente;
DENY SELECT ON V_RECETA_MEDICAMENTOS TO rol_paciente;
DENY SELECT ON V_HISTORIAL_RECETAS TO rol_paciente;
DENY SELECT ON V_HISTORIAL_MEDICO TO rol_paciente;
GO

--DOCTOR
--Su agenda, sus citas, historial medico y recetas
GRANT SELECT ON V_DATOS_PACIENTE TO rol_doctor;
GRANT SELECT ON V_CONSULTORIOS_DOCTORES TO rol_doctor;
GRANT SELECT ON V_CITAS_PENDIENTES_DOCTOR TO rol_doctor;
GRANT SELECT ON V_HISTORIAL_CITAS_DOCTOR TO rol_doctor;
GRANT SELECT ON V_HISTORIAL_MEDICO TO rol_doctor;
GRANT SELECT ON V_RECETA TO rol_doctor;
GRANT SELECT ON V_RECETA_MEDICAMENTOS TO rol_doctor;
GRANT SELECT ON V_HISTORIAL_RECETAS TO rol_doctor;
GRANT SELECT ON fn_AgendaDoctor TO rol_doctor;
GRANT EXECUTE ON sp_RegistrarHistorial TO rol_doctor;
GRANT EXECUTE ON sp_GenerarReceta TO rol_doctor;
GRANT EXECUTE ON sp_AgregarMedicamentoReceta TO rol_doctor;
GRANT EXECUTE ON sp_SolicitarCancelacionDoctor TO rol_doctor;
GRANT EXECUTE ON sp_MarcarNoAcudio TO rol_doctor;
GRANT EXECUTE ON sp_CitasMedico TO rol_doctor;
GRANT EXECUTE ON sp_RecetasMedico TO rol_doctor;
GRANT EXECUTE ON sp_HistorialCitasPaciente TO rol_doctor;
GO

--RECEPCIONISTA
--Usuarios, citas, cancelaciones, cobros y auditoria
GRANT SELECT ON V_USUARIOS TO rol_recepcionista;
GRANT SELECT ON V_DATOS_PACIENTE TO rol_recepcionista;
GRANT SELECT ON V_CONSULTORIOS_DOCTORES TO rol_recepcionista;
GRANT SELECT ON V_CITAS_RECEPCION TO rol_recepcionista;
GRANT SELECT ON V_COMPROBANTE_CITA TO rol_recepcionista;
GRANT SELECT ON V_CANCELACIONES TO rol_recepcionista;
GRANT SELECT ON V_TICKETS TO rol_recepcionista;
GRANT SELECT ON V_TICKET_DETALLE TO rol_recepcionista;
GRANT SELECT ON V_TICKETS_CITA TO rol_recepcionista;
GRANT SELECT ON V_BITACORA_CITAS TO rol_recepcionista;
GRANT EXECUTE ON fn_DoctorDisponible TO rol_recepcionista;
GRANT EXECUTE ON fn_TotalCita TO rol_recepcionista;
GRANT EXECUTE ON fn_TotalTicket TO rol_recepcionista;
GRANT EXECUTE ON fn_TotalPagadoPaciente TO rol_recepcionista;
GRANT EXECUTE ON sp_RegistrarPaciente TO rol_recepcionista;
GRANT EXECUTE ON sp_AltaEmpleado TO rol_recepcionista;
GRANT EXECUTE ON sp_BajaUsuario TO rol_recepcionista;
GRANT EXECUTE ON sp_AgendarCita TO rol_recepcionista;
GRANT EXECUTE ON sp_PagarCita TO rol_recepcionista;
GRANT EXECUTE ON sp_ResolverCancelacion TO rol_recepcionista;
GRANT EXECUTE ON sp_CancelarFaltaPago TO rol_recepcionista;
GRANT EXECUTE ON sp_ActualizarNoAcudio TO rol_recepcionista;
GRANT EXECUTE ON sp_MarcarNoAcudio TO rol_recepcionista;
GRANT EXECUTE ON sp_CrearTicket TO rol_recepcionista;
GRANT EXECUTE ON sp_AgregarServicioTicket TO rol_recepcionista;
GRANT EXECUTE ON sp_AgregarMedicamentoTicket TO rol_recepcionista;
GRANT EXECUTE ON sp_EmitirTicket TO rol_recepcionista;
GRANT EXECUTE ON sp_CitasMedico TO rol_recepcionista;
GRANT EXECUTE ON sp_CitasPaciente TO rol_recepcionista;
GO

--La recepcionista no ve recetas ni historial medico
DENY SELECT ON V_RECETA TO rol_recepcionista;
DENY SELECT ON V_RECETA_MEDICAMENTOS TO rol_recepcionista;
DENY SELECT ON V_HISTORIAL_RECETAS TO rol_recepcionista;
DENY SELECT ON V_HISTORIAL_MEDICO TO rol_recepcionista;
DENY SELECT ON V_HISTORIAL_CITAS_DOCTOR TO rol_recepcionista;
DENY SELECT ON RECETA TO rol_recepcionista;
DENY SELECT ON RECETA_MEDICAMENTO TO rol_recepcionista;
DENY SELECT ON HISTORIAL_MEDICO TO rol_recepcionista;
GO

--FARMACEUTICO
--Inventario, recetas para surtir y ventas
GRANT SELECT ON V_DATOS_PACIENTE TO rol_farmaceutico;
GRANT SELECT ON V_INVENTARIO TO rol_farmaceutico;
GRANT SELECT ON V_RECETA TO rol_farmaceutico;
GRANT SELECT ON V_RECETA_MEDICAMENTOS TO rol_farmaceutico;
GRANT SELECT ON V_TICKETS TO rol_farmaceutico;
GRANT SELECT ON V_TICKET_DETALLE TO rol_farmaceutico;
GRANT SELECT ON fn_MedicamentosBajoMinimo TO rol_farmaceutico;
GRANT EXECUTE ON fn_TotalTicket TO rol_farmaceutico;
GRANT EXECUTE ON sp_CrearTicket TO rol_farmaceutico;
GRANT EXECUTE ON sp_AgregarMedicamentoTicket TO rol_farmaceutico;
GRANT EXECUTE ON sp_AgregarServicioTicket TO rol_farmaceutico;
GRANT EXECUTE ON sp_DevolverMedicamento TO rol_farmaceutico;
GRANT EXECUTE ON sp_SurtirMedicamento TO rol_farmaceutico;
GRANT EXECUTE ON sp_EmitirTicket TO rol_farmaceutico;
GO

--El farmaceutico no ve el historial medico
DENY SELECT ON V_HISTORIAL_MEDICO TO rol_farmaceutico;
GO
