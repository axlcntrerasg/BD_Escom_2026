--Proyecto final Bases de Datos: SGBD Hospital
--Script 01: estructura de la base de datos

CREATE DATABASE HospitalDB;
GO
USE HospitalDB;
GO

--Usuarios del sistema (login)
CREATE TABLE USUARIO (
id_usuario INT IDENTITY(1,1) PRIMARY KEY,
username VARCHAR(50) NOT NULL,
contrasena VARCHAR(50) NOT NULL,
rol VARCHAR(15) NOT NULL,
activo BIT NOT NULL DEFAULT 1,
fecha_alta DATETIME NOT NULL DEFAULT GETDATE(),
CONSTRAINT UQ_USUARIO_username UNIQUE (username),
CONSTRAINT CK_USUARIO_rol CHECK (rol IN ('Admin','Recepcionista','Doctor','Paciente','Farmaceutico')),
CONSTRAINT CK_USUARIO_contrasena CHECK (LEN(contrasena) >= 8)
);
GO

--Especialidades y su costo de consulta
CREATE TABLE ESPECIALIDAD (
id_especialidad INT IDENTITY(1,1) PRIMARY KEY,
nombre VARCHAR(60) NOT NULL,
costo_consulta DECIMAL(10,2) NOT NULL,
CONSTRAINT UQ_ESPECIALIDAD_nombre UNIQUE (nombre),
CONSTRAINT CK_ESPECIALIDAD_costo CHECK (costo_consulta > 0)
);
GO

--Consultorios
CREATE TABLE CONSULTORIO (
id_consultorio INT IDENTITY(1,1) PRIMARY KEY,
numero VARCHAR(10) NOT NULL,
piso INT NOT NULL,
CONSTRAINT UQ_CONSULTORIO_numero UNIQUE (numero),
CONSTRAINT CK_CONSULTORIO_piso CHECK (piso >= 0)
);
GO

--Medicamentos de la farmacia (inventario)
CREATE TABLE MEDICAMENTO (
id_medicamento INT IDENTITY(1,1) PRIMARY KEY,
nombre VARCHAR(100) NOT NULL,
presentacion VARCHAR(50) NOT NULL,
precio DECIMAL(10,2) NOT NULL,
stock INT NOT NULL DEFAULT 0,
CONSTRAINT UQ_MEDICAMENTO UNIQUE (nombre, presentacion),
CONSTRAINT CK_MEDICAMENTO_precio CHECK (precio > 0),
CONSTRAINT CK_MEDICAMENTO_stock CHECK (stock >= 0)
);
GO

--Servicios extras (inyeccion, vacuna, curacion...)
CREATE TABLE SERVICIO (
id_servicio INT IDENTITY(1,1) PRIMARY KEY,
nombre VARCHAR(80) NOT NULL,
precio DECIMAL(10,2) NOT NULL,
CONSTRAINT UQ_SERVICIO_nombre UNIQUE (nombre),
CONSTRAINT CK_SERVICIO_precio CHECK (precio > 0)
);
GO

--Empleados (recepcionista, farmaceutico y doctores)
CREATE TABLE EMPLEADO (
num_empleado INT IDENTITY(1,1) PRIMARY KEY,
id_usuario INT NOT NULL,
nombre VARCHAR(60) NOT NULL,
ap_paterno VARCHAR(60) NOT NULL,
ap_materno VARCHAR(60) NULL,
curp CHAR(18) NOT NULL,
telefono CHAR(10) NOT NULL,
correo VARCHAR(100) NOT NULL,
fecha_ingreso DATE NOT NULL DEFAULT GETDATE(),
CONSTRAINT UQ_EMPLEADO_usuario UNIQUE (id_usuario),
CONSTRAINT UQ_EMPLEADO_curp UNIQUE (curp),
CONSTRAINT UQ_EMPLEADO_correo UNIQUE (correo),
CONSTRAINT FK_EMPLEADO_USUARIO FOREIGN KEY (id_usuario) REFERENCES USUARIO (id_usuario),
CONSTRAINT CK_EMPLEADO_curp CHECK (LEN(curp) = 18),
CONSTRAINT CK_EMPLEADO_telefono CHECK (LEN(telefono) = 10),
CONSTRAINT CK_EMPLEADO_correo CHECK (correo LIKE '%@%.%')
);
GO

--Doctores: especialidad, consultorio y jornada
CREATE TABLE DOCTOR (
num_empleado INT PRIMARY KEY,
cedula_profesional VARCHAR(8) NOT NULL,
id_especialidad INT NOT NULL,
id_consultorio INT NOT NULL,
hora_entrada TIME NOT NULL,
hora_salida TIME NOT NULL,
CONSTRAINT UQ_DOCTOR_cedula UNIQUE (cedula_profesional),
CONSTRAINT FK_DOCTOR_EMPLEADO FOREIGN KEY (num_empleado) REFERENCES EMPLEADO (num_empleado),
CONSTRAINT FK_DOCTOR_ESPECIALIDAD FOREIGN KEY (id_especialidad) REFERENCES ESPECIALIDAD (id_especialidad),
CONSTRAINT FK_DOCTOR_CONSULTORIO FOREIGN KEY (id_consultorio) REFERENCES CONSULTORIO (id_consultorio),
CONSTRAINT CK_DOCTOR_cedula CHECK (LEN(cedula_profesional) BETWEEN 7 AND 8),
CONSTRAINT CK_DOCTOR_jornada CHECK (hora_salida > hora_entrada)
);
GO

--Pacientes
CREATE TABLE PACIENTE (
id_paciente INT IDENTITY(1,1) PRIMARY KEY,
id_usuario INT NOT NULL,
nombre VARCHAR(60) NOT NULL,
ap_paterno VARCHAR(60) NOT NULL,
ap_materno VARCHAR(60) NULL,
curp CHAR(18) NOT NULL,
fecha_nacimiento DATE NOT NULL,
sexo CHAR(1) NOT NULL,
tipo_sangre VARCHAR(3) NULL,
telefono CHAR(10) NOT NULL,
correo VARCHAR(100) NOT NULL,
fecha_registro DATETIME NOT NULL DEFAULT GETDATE(),
CONSTRAINT UQ_PACIENTE_usuario UNIQUE (id_usuario),
CONSTRAINT UQ_PACIENTE_curp UNIQUE (curp),
CONSTRAINT UQ_PACIENTE_correo UNIQUE (correo),
CONSTRAINT FK_PACIENTE_USUARIO FOREIGN KEY (id_usuario) REFERENCES USUARIO (id_usuario),
CONSTRAINT CK_PACIENTE_curp CHECK (LEN(curp) = 18),
CONSTRAINT CK_PACIENTE_sexo CHECK (sexo IN ('M','F')),
CONSTRAINT CK_PACIENTE_sangre CHECK (tipo_sangre IN ('A+','A-','B+','B-','AB+','AB-','O+','O-')),
CONSTRAINT CK_PACIENTE_telefono CHECK (LEN(telefono) = 10),
CONSTRAINT CK_PACIENTE_correo CHECK (correo LIKE '%@%.%')
);
GO

--Historial medico: el doctor registra los datos del paciente en cada consulta
CREATE TABLE HISTORIAL_MEDICO (
id_historial INT IDENTITY(1,1) PRIMARY KEY,
id_paciente INT NOT NULL,
fecha DATETIME NOT NULL DEFAULT GETDATE(),
peso DECIMAL(5,2) NULL,
estatura DECIMAL(3,2) NULL,
presion VARCHAR(7) NULL,
temperatura DECIMAL(4,1) NULL,
alergias VARCHAR(500) NULL,
padecimientos_previos VARCHAR(500) NULL,
observaciones VARCHAR(500) NULL,
CONSTRAINT FK_HISTORIAL_PACIENTE FOREIGN KEY (id_paciente) REFERENCES PACIENTE (id_paciente),
CONSTRAINT CK_HISTORIAL_peso CHECK (peso > 0),
CONSTRAINT CK_HISTORIAL_estatura CHECK (estatura > 0),
CONSTRAINT CK_HISTORIAL_presion CHECK (presion LIKE '%/%'),
CONSTRAINT CK_HISTORIAL_temperatura CHECK (temperatura BETWEEN 30 AND 45)
);
GO

--Citas
CREATE TABLE CITA (
folio_cita INT IDENTITY(1,1) PRIMARY KEY,
id_paciente INT NOT NULL,
num_empleado_doctor INT NOT NULL,
fecha_cita DATE NOT NULL,
hora_cita TIME NOT NULL,
fecha_registro DATETIME NOT NULL DEFAULT GETDATE(),
costo DECIMAL(10,2) NOT NULL,
linea_pago VARCHAR(20) NOT NULL,
estatus VARCHAR(30) NOT NULL DEFAULT 'Agendada pendiente de pago',
CONSTRAINT UQ_CITA_linea_pago UNIQUE (linea_pago),
CONSTRAINT FK_CITA_PACIENTE FOREIGN KEY (id_paciente) REFERENCES PACIENTE (id_paciente),
CONSTRAINT FK_CITA_DOCTOR FOREIGN KEY (num_empleado_doctor) REFERENCES DOCTOR (num_empleado),
CONSTRAINT CK_CITA_costo CHECK (costo > 0),
CONSTRAINT CK_CITA_bloque CHECK (DATEPART(MINUTE, hora_cita) IN (0, 30)),
CONSTRAINT CK_CITA_estatus CHECK (estatus IN ('Agendada pendiente de pago','Pagada pendiente por atender','Cancelada falta de pago','Cancelada paciente','Cancelada doctor','Atendida','No acudio'))
);
GO

--Cancelaciones de citas (paciente, doctor o sistema); la del doctor la aprueba la recepcionista
CREATE TABLE CANCELACION (
id_cancelacion INT IDENTITY(1,1) PRIMARY KEY,
folio_cita INT NOT NULL,
solicitada_por VARCHAR(15) NOT NULL,
motivo VARCHAR(250) NULL,
fecha_solicitud DATETIME NOT NULL DEFAULT GETDATE(),
estado VARCHAR(10) NOT NULL DEFAULT 'Aprobada',
aprobada_por INT NULL,
aplica_politica BIT NOT NULL DEFAULT 0,
porcentaje_devolucion INT NOT NULL DEFAULT 0,
monto_devuelto DECIMAL(10,2) NOT NULL DEFAULT 0,
CONSTRAINT FK_CANCELACION_CITA FOREIGN KEY (folio_cita) REFERENCES CITA (folio_cita),
CONSTRAINT FK_CANCELACION_EMPLEADO FOREIGN KEY (aprobada_por) REFERENCES EMPLEADO (num_empleado),
CONSTRAINT CK_CANCELACION_solicitante CHECK (solicitada_por IN ('Paciente','Doctor','Sistema')),
CONSTRAINT CK_CANCELACION_estado CHECK (estado IN ('Pendiente','Aprobada','Rechazada')),
CONSTRAINT CK_CANCELACION_porcentaje CHECK (porcentaje_devolucion IN (0,50,100)),
CONSTRAINT CK_CANCELACION_monto CHECK (monto_devuelto >= 0)
);
GO

--Recetas (una por cita)
CREATE TABLE RECETA (
folio_receta INT IDENTITY(1,1) PRIMARY KEY,
folio_cita INT NOT NULL,
fecha DATETIME NOT NULL DEFAULT GETDATE(),
diagnostico VARCHAR(500) NOT NULL,
tratamiento VARCHAR(500) NOT NULL,
observaciones VARCHAR(500) NULL,
CONSTRAINT UQ_RECETA_cita UNIQUE (folio_cita),
CONSTRAINT FK_RECETA_CITA FOREIGN KEY (folio_cita) REFERENCES CITA (folio_cita)
);
GO

--Medicamentos recetados (texto, sin relacion con MEDICAMENTO)
CREATE TABLE RECETA_MEDICAMENTO (
id_renglon INT IDENTITY(1,1) PRIMARY KEY,
folio_receta INT NOT NULL,
medicamento VARCHAR(100) NOT NULL,
dosis VARCHAR(150) NOT NULL,
duracion VARCHAR(50) NOT NULL,
CONSTRAINT FK_RM_RECETA FOREIGN KEY (folio_receta) REFERENCES RECETA (folio_receta)
);
GO

--Pago de la cita
CREATE TABLE PAGO_CITA (
id_pago INT IDENTITY(1,1) PRIMARY KEY,
folio_cita INT NOT NULL,
monto DECIMAL(10,2) NOT NULL,
fecha_pago DATETIME NOT NULL DEFAULT GETDATE(),
metodo_pago VARCHAR(15) NOT NULL,
CONSTRAINT UQ_PAGO_CITA_folio UNIQUE (folio_cita),
CONSTRAINT FK_PAGO_CITA_CITA FOREIGN KEY (folio_cita) REFERENCES CITA (folio_cita),
CONSTRAINT CK_PAGO_CITA_monto CHECK (monto > 0),
CONSTRAINT CK_PAGO_CITA_metodo CHECK (metodo_pago IN ('Efectivo','Tarjeta','Transferencia'))
);
GO

--Ticket de servicios y medicamentos
CREATE TABLE TICKET (
id_ticket INT IDENTITY(1,1) PRIMARY KEY,
fecha DATETIME NOT NULL DEFAULT GETDATE(),
num_empleado INT NOT NULL,
id_paciente INT NULL,
nombre_cliente VARCHAR(120) NULL,
metodo_pago VARCHAR(15) NOT NULL,
subtotal_servicios DECIMAL(10,2) NOT NULL DEFAULT 0,
subtotal_medicamentos DECIMAL(10,2) NOT NULL DEFAULT 0,
total DECIMAL(10,2) NOT NULL DEFAULT 0,
CONSTRAINT FK_TICKET_EMPLEADO FOREIGN KEY (num_empleado) REFERENCES EMPLEADO (num_empleado),
CONSTRAINT FK_TICKET_PACIENTE FOREIGN KEY (id_paciente) REFERENCES PACIENTE (id_paciente),
CONSTRAINT CK_TICKET_metodo CHECK (metodo_pago IN ('Efectivo','Tarjeta','Transferencia')),
CONSTRAINT CK_TICKET_montos CHECK (subtotal_servicios >= 0 AND subtotal_medicamentos >= 0 AND total >= 0)
);
GO

--Servicios cobrados en cada ticket
CREATE TABLE PAGO_SERVICIO (
id_ticket INT NOT NULL,
id_servicio INT NOT NULL,
cantidad INT NOT NULL,
precio_unitario DECIMAL(10,2) NOT NULL,
PRIMARY KEY (id_ticket, id_servicio),
CONSTRAINT FK_PS_TICKET FOREIGN KEY (id_ticket) REFERENCES TICKET (id_ticket),
CONSTRAINT FK_PS_SERVICIO FOREIGN KEY (id_servicio) REFERENCES SERVICIO (id_servicio),
CONSTRAINT CK_PS_cantidad CHECK (cantidad > 0),
CONSTRAINT CK_PS_precio CHECK (precio_unitario > 0)
);
GO

--Medicamentos vendidos en cada ticket
CREATE TABLE PAGO_MEDICAMENTO (
id_ticket INT NOT NULL,
id_medicamento INT NOT NULL,
cantidad INT NOT NULL,
precio_unitario DECIMAL(10,2) NOT NULL,
PRIMARY KEY (id_ticket, id_medicamento),
CONSTRAINT FK_PM_TICKET FOREIGN KEY (id_ticket) REFERENCES TICKET (id_ticket),
CONSTRAINT FK_PM_MEDICAMENTO FOREIGN KEY (id_medicamento) REFERENCES MEDICAMENTO (id_medicamento),
CONSTRAINT CK_PM_cantidad CHECK (cantidad > 0),
CONSTRAINT CK_PM_precio CHECK (precio_unitario > 0)
);
GO

--Ticket de la cita (sin llaves foraneas, lo llena un trigger)
CREATE TABLE TICKET_CITA (
folio_ticket INT IDENTITY(1,1) PRIMARY KEY,
fecha DATETIME NOT NULL DEFAULT GETDATE(),
folio_cita INT NOT NULL,
paciente VARCHAR(190) NOT NULL,
doctor VARCHAR(190) NOT NULL,
especialidad VARCHAR(60) NOT NULL,
consultorio VARCHAR(10) NOT NULL,
fecha_cita DATE NOT NULL,
hora_cita TIME NOT NULL,
metodo_pago VARCHAR(15) NOT NULL,
usuario VARCHAR(50) NOT NULL,
subtotal DECIMAL(10,2) NOT NULL,
monto_devuelto DECIMAL(10,2) NOT NULL DEFAULT 0,
total DECIMAL(10,2) NOT NULL,
CONSTRAINT UQ_TICKET_CITA_folio UNIQUE (folio_cita),
CONSTRAINT CK_TICKET_CITA_metodo CHECK (metodo_pago IN ('Efectivo','Tarjeta','Transferencia')),
CONSTRAINT CK_TICKET_CITA_montos CHECK (subtotal > 0 AND monto_devuelto >= 0 AND monto_devuelto <= subtotal AND total >= 0)
);
GO

--Bitacora de movimientos de la cita (sin llaves foraneas, la llenan los triggers)
CREATE TABLE BITACORA_HISTORIAL_CITA (
id_historial INT IDENTITY(1,1) PRIMARY KEY,
fecha_mov DATETIME NOT NULL DEFAULT GETDATE(),
usuario VARCHAR(50) NOT NULL,
maquina_ip VARCHAR(50) NULL,
folio_cita INT NOT NULL,
fecha_cita DATE NOT NULL,
hora_cita TIME NOT NULL,
id_paciente INT NOT NULL,
id_doctor INT NOT NULL,
id_especialidad INT NOT NULL,
especialidad VARCHAR(60) NOT NULL,
consultorio VARCHAR(10) NOT NULL,
estatus_anterior VARCHAR(30) NULL,
estatus_cita VARCHAR(30) NOT NULL,
costo DECIMAL(10,2) NOT NULL,
folio_receta INT NULL,
politica_cancela VARCHAR(50) NULL,
monto_devuelto DECIMAL(10,2) NULL,
CONSTRAINT CK_BITACORA_estatus CHECK (estatus_cita IN ('Agendada pendiente de pago','Pagada pendiente por atender','Cancelada falta de pago','Cancelada paciente','Cancelada doctor','Atendida','No acudio'))
);
GO
