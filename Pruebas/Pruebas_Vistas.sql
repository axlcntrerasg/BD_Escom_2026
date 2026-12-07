--Proyecto final Bases de Datos: SGBD Hospital
--Pruebas de las vistas (se corre despues del script 04)

USE HospitalDB;
GO

--PACIENTE

--Datos del paciente 1
SELECT * FROM V_DATOS_PACIENTE WHERE id_paciente = 1;

--Todas las citas del paciente 1
SELECT * FROM V_CITAS_PACIENTE WHERE id_paciente = 1 ORDER BY fecha_cita;

--Citas del paciente 1 que siguen pendientes
SELECT * FROM V_CITAS_PACIENTE WHERE id_paciente = 1 AND estatus IN ('Agendada pendiente de pago', 'Pagada pendiente por atender');

--Citas canceladas con lo que se devolvio
SELECT folio_cita, paciente, estatus, monto_pagado, monto_devuelto FROM V_CITAS_PACIENTE WHERE estatus LIKE 'Cancelada%';

--Comprobante de la cita 1
SELECT * FROM V_COMPROBANTE_CITA WHERE folio_cita = 1;

--DOCTORES, CONSULTORIOS Y ESPECIALIDADES

--Doctores activos de Cardiologia
SELECT * FROM V_DOCTORES WHERE especialidad = 'Cardiología' AND activo = 1;

--Doctores del turno matutino
SELECT doctor, especialidad, consultorio, hora_entrada, hora_salida FROM V_DOCTORES WHERE turno = 'Matutino';

--Que doctores estan en el consultorio C-101
SELECT * FROM V_CONSULTORIOS_DOCTORES WHERE consultorio = 'C-101';

--Cuantos doctores hay en cada consultorio
SELECT consultorio, COUNT(num_empleado) AS doctores FROM V_CONSULTORIOS_DOCTORES GROUP BY consultorio;

--Especialidades y cuantos doctores activos tienen (minimo 4)
SELECT * FROM V_ESPECIALIDADES ORDER BY especialidad;

--DOCTOR

--Agenda del doctor 7 (citas pagadas de hoy en adelante)
SELECT * FROM V_CITAS_PENDIENTES_DOCTOR WHERE num_empleado_doctor = 7 ORDER BY fecha_cita, hora_cita;

--Citas que ya termino el doctor 3
SELECT * FROM V_HISTORIAL_CITAS_DOCTOR WHERE num_empleado_doctor = 3;

--Receta 1
SELECT * FROM V_RECETA WHERE folio_receta = 1;

--Medicamentos de la receta 1
SELECT * FROM V_RECETA_MEDICAMENTOS WHERE folio_receta = 1;

--Recetas del paciente 1
SELECT * FROM V_HISTORIAL_RECETAS WHERE id_paciente = 1 ORDER BY fecha;

--Historial medico del paciente 1 (como va cambiando su peso y presion)
SELECT * FROM V_HISTORIAL_MEDICO WHERE id_paciente = 1 ORDER BY fecha;

--RECEPCION

--Buscar un usuario por su nombre de usuario
SELECT * FROM V_USUARIOS WHERE username = 'maria.lopez';

--Buscar un usuario por su nombre real
SELECT * FROM V_USUARIOS WHERE nombre_completo LIKE '%García%';

--Cuantos usuarios hay de cada rol
SELECT rol, COUNT(*) AS usuarios FROM V_USUARIOS GROUP BY rol;

--Citas que no estan pagadas
SELECT * FROM V_CITAS_RECEPCION WHERE pagada = 'No';

--Citas de cada estatus
SELECT estatus, COUNT(*) AS citas FROM V_CITAS_RECEPCION GROUP BY estatus;

--Cancelaciones de doctor (las que revisa la recepcionista)
SELECT * FROM V_CANCELACIONES WHERE solicitada_por = 'Doctor';

--Cancelaciones pendientes de aprobar
SELECT * FROM V_CANCELACIONES WHERE estado = 'Pendiente';

--FARMACIA Y TICKETS

--Inventario completo
SELECT * FROM V_INVENTARIO ORDER BY stock;

--Medicamentos con stock bajo o agotados (con los datos de prueba sale vacia, todos tienen 20 o mas)
SELECT * FROM V_INVENTARIO WHERE estado_stock <> 'Disponible';

--Renglones del ticket 1
SELECT * FROM V_TICKET_DETALLE WHERE id_ticket = 1;

--Encabezado del ticket 1
SELECT * FROM V_TICKETS WHERE id_ticket = 1;

--Ventas a publico en general (sin ser paciente)
SELECT * FROM V_TICKETS WHERE id_paciente IS NULL;

--Total vendido por metodo de pago
SELECT metodo_pago, SUM(total) AS total_vendido FROM V_TICKETS GROUP BY metodo_pago;

--AUDITORIA

--Tickets de las citas con lo pagado y lo devuelto
SELECT * FROM V_TICKETS_CITA ORDER BY folio_ticket;

--Tickets de cita con devolucion
SELECT * FROM V_TICKETS_CITA WHERE monto_devuelto > 0;

--Todos los movimientos de la cita 17
SELECT * FROM V_BITACORA_CITAS WHERE folio_cita = 17 ORDER BY fecha_mov;

--Movimientos que hizo la recepcionista
SELECT * FROM V_BITACORA_CITAS WHERE usuario = 'login_recepcionista';

--FUNCIONES QUE USAN VISTAS

--Total que ha pagado el paciente 1
SELECT dbo.fn_TotalPagadoPaciente(1) AS total_pagado;

--Medicamentos con menos de 50 piezas
SELECT * FROM dbo.fn_MedicamentosBajoMinimo(50);
