--Proyecto final Bases de Datos: SGBD Hospital
--Script 08: pruebas y consultas de auditoria (solo consultas, no cambian nada)

USE HospitalDB;
GO

--Usuario y contrasena de los diferentes roles

--Administrador
--Usuario: admin
--Contrasena: Admin2026!

--Recepcionista
--Usuario: mariana.ortega
--Contrasena: Recep2026!

--Doctor
--Usuario: dr.garcia
--Contrasena: Doctor2026!

--Doctor
--Usuario: dr.carrillo
--Contrasena: Doctor2026!

--Farmaceutico
--Usuario: patricia.cervantes
--Contrasena: Farma2026!

--Paciente
--Usuario: maria.lopez
--Contrasena: Paciente2026!

--USUARIOS

--1. Todos los pacientes con su usuario (JOIN)
SELECT PACIENTE.id_paciente, USUARIO.username, PACIENTE.nombre, PACIENTE.ap_paterno, PACIENTE.curp, PACIENTE.correo, USUARIO.fecha_alta
FROM PACIENTE
JOIN USUARIO ON USUARIO.id_usuario = PACIENTE.id_usuario
ORDER BY USUARIO.fecha_alta DESC;

--2. Cuantos usuarios hay en cada rol (GROUP BY)
SELECT rol, COUNT(*) AS usuarios
FROM USUARIO
GROUP BY rol;

--3. Buscar un usuario por su username (WHERE)
SELECT id_usuario, username, rol, activo, fecha_alta
FROM USUARIO
WHERE username = 'maria.lopez';

--4. Buscar un usuario por su nombre real (vista)
SELECT * FROM V_USUARIOS WHERE nombre_completo LIKE '%García%';

--DOCTORES Y CONSULTORIOS

--5. Doctores con su especialidad, consultorio y horario (JOIN)
SELECT DOCTOR.num_empleado, EMPLEADO.nombre, EMPLEADO.ap_paterno, ESPECIALIDAD.nombre AS especialidad, CONSULTORIO.numero AS consultorio, DOCTOR.hora_entrada, DOCTOR.hora_salida
FROM DOCTOR
JOIN EMPLEADO ON EMPLEADO.num_empleado = DOCTOR.num_empleado
JOIN ESPECIALIDAD ON ESPECIALIDAD.id_especialidad = DOCTOR.id_especialidad
JOIN CONSULTORIO ON CONSULTORIO.id_consultorio = DOCTOR.id_consultorio
ORDER BY ESPECIALIDAD.nombre, EMPLEADO.ap_paterno;

--6. Cuantos doctores hay por especialidad (LEFT JOIN y GROUP BY)
SELECT ESPECIALIDAD.nombre AS especialidad, COUNT(DOCTOR.num_empleado) AS doctores
FROM ESPECIALIDAD
LEFT JOIN DOCTOR ON DOCTOR.id_especialidad = ESPECIALIDAD.id_especialidad
GROUP BY ESPECIALIDAD.nombre;

--7. Doctores de una especialidad (WHERE)
SELECT EMPLEADO.nombre, EMPLEADO.ap_paterno, DOCTOR.cedula_profesional, DOCTOR.hora_entrada, DOCTOR.hora_salida
FROM DOCTOR
JOIN EMPLEADO ON EMPLEADO.num_empleado = DOCTOR.num_empleado
JOIN ESPECIALIDAD ON ESPECIALIDAD.id_especialidad = DOCTOR.id_especialidad
WHERE ESPECIALIDAD.nombre = 'Cardiología';

--8. Que doctores estan en cada consultorio y en que turno (vista)
SELECT * FROM V_CONSULTORIOS_DOCTORES ORDER BY consultorio, hora_entrada;

--9. Que doctores comparten consultorio, solo Cardiologia (JOIN)
SELECT CONSULTORIO.numero AS consultorio, EMPLEADO.nombre, EMPLEADO.ap_paterno, DOCTOR.hora_entrada, DOCTOR.hora_salida
FROM CONSULTORIO
JOIN DOCTOR ON DOCTOR.id_consultorio = CONSULTORIO.id_consultorio
JOIN EMPLEADO ON EMPLEADO.num_empleado = DOCTOR.num_empleado
JOIN ESPECIALIDAD ON ESPECIALIDAD.id_especialidad = DOCTOR.id_especialidad
WHERE ESPECIALIDAD.nombre = 'Cardiología'
ORDER BY CONSULTORIO.numero, DOCTOR.hora_entrada;

--10. Especialidades con su costo y cuantos doctores activos tiene cada una (vista)
SELECT * FROM V_ESPECIALIDADES ORDER BY especialidad;

--11. Cuantos doctores hay en cada consultorio (LEFT JOIN y GROUP BY)
SELECT CONSULTORIO.numero AS consultorio, CONSULTORIO.piso, COUNT(DOCTOR.num_empleado) AS doctores
FROM CONSULTORIO
LEFT JOIN DOCTOR ON DOCTOR.id_consultorio = CONSULTORIO.id_consultorio
GROUP BY CONSULTORIO.numero, CONSULTORIO.piso
ORDER BY CONSULTORIO.numero;

--CITAS

--12. Todas las citas de un paciente por su usuario (JOIN)
SELECT CITA.folio_cita, CITA.fecha_cita, CITA.hora_cita, ESPECIALIDAD.nombre AS especialidad, EMPLEADO.nombre, EMPLEADO.ap_paterno, CITA.costo, CITA.estatus
FROM CITA
JOIN PACIENTE ON PACIENTE.id_paciente = CITA.id_paciente
JOIN USUARIO ON USUARIO.id_usuario = PACIENTE.id_usuario
JOIN DOCTOR ON DOCTOR.num_empleado = CITA.num_empleado_doctor
JOIN EMPLEADO ON EMPLEADO.num_empleado = DOCTOR.num_empleado
JOIN ESPECIALIDAD ON ESPECIALIDAD.id_especialidad = DOCTOR.id_especialidad
WHERE USUARIO.username = 'maria.lopez'
ORDER BY CITA.fecha_cita DESC;

--13. Todas las citas de un doctor con su paciente por su usuario (JOIN)
SELECT CITA.folio_cita, CITA.fecha_cita, CITA.hora_cita, PACIENTE.nombre, PACIENTE.ap_paterno, CITA.estatus
FROM CITA
JOIN PACIENTE ON PACIENTE.id_paciente = CITA.id_paciente
JOIN EMPLEADO ON EMPLEADO.num_empleado = CITA.num_empleado_doctor
JOIN USUARIO ON USUARIO.id_usuario = EMPLEADO.id_usuario
WHERE USUARIO.username = 'dr.garcia'
ORDER BY CITA.fecha_cita, CITA.hora_cita;

--14. Cuantas citas hay en cada estatus (GROUP BY)
SELECT estatus, COUNT(*) AS citas
FROM CITA
GROUP BY estatus;

--15. Todo sobre una cita: paciente, doctor, especialidad y consultorio, folio 12 (JOIN)
SELECT CITA.folio_cita, CITA.fecha_cita, CITA.hora_cita, PACIENTE.nombre, PACIENTE.ap_paterno, EMPLEADO.nombre, EMPLEADO.ap_paterno,
ESPECIALIDAD.nombre AS especialidad, CONSULTORIO.numero AS consultorio, CITA.costo, CITA.linea_pago, CITA.estatus
FROM CITA
JOIN PACIENTE ON PACIENTE.id_paciente = CITA.id_paciente
JOIN DOCTOR ON DOCTOR.num_empleado = CITA.num_empleado_doctor
JOIN EMPLEADO ON EMPLEADO.num_empleado = DOCTOR.num_empleado
JOIN ESPECIALIDAD ON ESPECIALIDAD.id_especialidad = DOCTOR.id_especialidad
JOIN CONSULTORIO ON CONSULTORIO.id_consultorio = DOCTOR.id_consultorio
WHERE CITA.folio_cita = 12;

--16. Comprobante de una cita (vista)
SELECT * FROM V_COMPROBANTE_CITA WHERE folio_cita = 12;

--17. Citas pendientes de pago y hasta cuando pueden pagarse, 8 horas despues de agendar (vista)
SELECT folio_cita, paciente, doctor, fecha_cita, hora_cita, costo, linea_pago, fecha_registro, fecha_limite_pago
FROM V_CITAS_PACIENTE
WHERE estatus = 'Agendada pendiente de pago';

--18. Agenda de un doctor: citas pagadas de hoy en adelante (vista)
SELECT * FROM V_CITAS_PENDIENTES_DOCTOR WHERE num_empleado_doctor = 7 ORDER BY fecha_cita, hora_cita;

--19. Cuantas citas ha atendido cada doctor (LEFT JOIN y GROUP BY)
SELECT EMPLEADO.nombre, EMPLEADO.ap_paterno, COUNT(CITA.folio_cita) AS citas_atendidas
FROM EMPLEADO
JOIN DOCTOR ON DOCTOR.num_empleado = EMPLEADO.num_empleado
LEFT JOIN CITA ON CITA.num_empleado_doctor = DOCTOR.num_empleado AND CITA.estatus = 'Atendida'
GROUP BY EMPLEADO.nombre, EMPLEADO.ap_paterno
ORDER BY citas_atendidas DESC;

--20. Que paciente tiene mas citas (GROUP BY)
SELECT PACIENTE.nombre, PACIENTE.ap_paterno, COUNT(CITA.folio_cita) AS citas
FROM PACIENTE
JOIN CITA ON CITA.id_paciente = PACIENTE.id_paciente
GROUP BY PACIENTE.nombre, PACIENTE.ap_paterno
ORDER BY COUNT(CITA.folio_cita) DESC;

--PAGOS Y CANCELACIONES

--21. Cuanto dinero ha entrado por citas, por metodo de pago (SUM)
SELECT metodo_pago, SUM(monto) AS total
FROM PAGO_CITA
GROUP BY metodo_pago;

--22. Cancelaciones: quien la pidio, quien la resolvio y cuanto se devolvio (vista)
SELECT * FROM V_CANCELACIONES ORDER BY fecha_solicitud DESC;

--23. Cancelaciones del doctor que la recepcionista no ha resuelto (JOIN)
SELECT CANCELACION.id_cancelacion, CANCELACION.folio_cita, EMPLEADO.nombre, EMPLEADO.ap_paterno, CANCELACION.motivo, CANCELACION.fecha_solicitud
FROM CANCELACION
JOIN CITA ON CITA.folio_cita = CANCELACION.folio_cita
JOIN EMPLEADO ON EMPLEADO.num_empleado = CITA.num_empleado_doctor
WHERE CANCELACION.estado = 'Pendiente';

--24. Cuanto se ha quedado el hospital por citas: lo pagado menos lo devuelto (SUM)
SELECT SUM(subtotal) AS pagado, SUM(monto_devuelto) AS devuelto, SUM(total) AS total
FROM TICKET_CITA;

--25. Cuantas cancelaciones pidio cada quien y cuanto se devolvio (GROUP BY)
SELECT solicitada_por, COUNT(*) AS cancelaciones, SUM(monto_devuelto) AS devuelto
FROM CANCELACION
WHERE estado = 'Aprobada'
GROUP BY solicitada_por;

--26. Tickets de las citas de un paciente (vista)
SELECT * FROM V_TICKETS_CITA WHERE id_paciente = 1;

--HISTORIAL MEDICO Y RECETAS

--27. Historial medico de un paciente (vista)
SELECT * FROM V_HISTORIAL_MEDICO WHERE id_paciente = 1 ORDER BY fecha;

--28. Receta con sus medicamentos (vista)
SELECT V_RECETA.folio_receta, V_RECETA.fecha, V_RECETA.paciente, V_RECETA.doctor, V_RECETA.diagnostico, V_RECETA.tratamiento,
V_RECETA_MEDICAMENTOS.medicamento, V_RECETA_MEDICAMENTOS.dosis, V_RECETA_MEDICAMENTOS.duracion
FROM V_RECETA
JOIN V_RECETA_MEDICAMENTOS ON V_RECETA_MEDICAMENTOS.folio_receta = V_RECETA.folio_receta
WHERE V_RECETA.folio_receta = 1;

--29. Historial de recetas de un paciente (vista)
SELECT * FROM V_HISTORIAL_RECETAS WHERE id_paciente = 1 ORDER BY fecha;

--30. Recetas que ha hecho un doctor por su usuario (JOIN)
SELECT RECETA.folio_receta, RECETA.fecha, PACIENTE.nombre, PACIENTE.ap_paterno, RECETA.diagnostico, RECETA.tratamiento
FROM RECETA
JOIN CITA ON CITA.folio_cita = RECETA.folio_cita
JOIN PACIENTE ON PACIENTE.id_paciente = CITA.id_paciente
JOIN EMPLEADO ON EMPLEADO.num_empleado = CITA.num_empleado_doctor
JOIN USUARIO ON USUARIO.id_usuario = EMPLEADO.id_usuario
WHERE USUARIO.username = 'dr.garcia';

--31. Pacientes con alergias registradas en su historial (JOIN y WHERE)
SELECT PACIENTE.nombre, PACIENTE.ap_paterno, HISTORIAL_MEDICO.fecha, HISTORIAL_MEDICO.alergias
FROM HISTORIAL_MEDICO
JOIN PACIENTE ON PACIENTE.id_paciente = HISTORIAL_MEDICO.id_paciente
WHERE HISTORIAL_MEDICO.alergias <> 'Ninguna'
ORDER BY PACIENTE.ap_paterno;

--FARMACIA Y VENTAS

--32. Medicamentos con poco stock, menos de 50 piezas (vista)
SELECT * FROM V_INVENTARIO WHERE stock < 50 ORDER BY stock;

--33. Medicamentos mas vendidos (JOIN y SUM)
SELECT MEDICAMENTO.nombre, MEDICAMENTO.presentacion, SUM(PAGO_MEDICAMENTO.cantidad) AS piezas_vendidas
FROM PAGO_MEDICAMENTO
JOIN MEDICAMENTO ON MEDICAMENTO.id_medicamento = PAGO_MEDICAMENTO.id_medicamento
GROUP BY MEDICAMENTO.nombre, MEDICAMENTO.presentacion
ORDER BY piezas_vendidas DESC;

--34. Cuanto se ha vendido en total en servicios y farmacia (SUM)
SELECT SUM(subtotal_servicios) AS servicios, SUM(subtotal_medicamentos) AS medicamentos, SUM(total) AS total
FROM TICKET;

--35. Detalle de un ticket: servicios y medicamentos (vista)
SELECT * FROM V_TICKET_DETALLE WHERE id_ticket = 1;

--36. Inventario completo con piezas vendidas y estado del stock (vista)
SELECT * FROM V_INVENTARIO ORDER BY nombre;

--37. Servicios mas cobrados (JOIN y SUM)
SELECT SERVICIO.nombre, SUM(PAGO_SERVICIO.cantidad) AS veces_cobrado, SUM(PAGO_SERVICIO.cantidad * PAGO_SERVICIO.precio_unitario) AS total
FROM PAGO_SERVICIO
JOIN SERVICIO ON SERVICIO.id_servicio = PAGO_SERVICIO.id_servicio
GROUP BY SERVICIO.nombre
ORDER BY veces_cobrado DESC;

--38. Ventas a publico en general, sin ser paciente (WHERE)
SELECT id_ticket, fecha, nombre_cliente, total
FROM TICKET
WHERE id_paciente IS NULL;

--AUDITORIA

--39. Movimientos de una cita en la bitacora (vista)
SELECT * FROM V_BITACORA_CITAS WHERE folio_cita = 17 ORDER BY fecha_mov;

--40. Cuantos movimientos hizo cada usuario en la bitacora (GROUP BY)
SELECT usuario, COUNT(*) AS movimientos
FROM BITACORA_HISTORIAL_CITA
GROUP BY usuario;

--41. Tickets de cita con devolucion (vista)
SELECT * FROM V_TICKETS_CITA WHERE monto_devuelto > 0;

--42. Citas canceladas con su politica de devolucion en la bitacora (WHERE)
SELECT folio_cita, fecha_mov, estatus_anterior, estatus_cita, politica_cancela, monto_devuelto
FROM BITACORA_HISTORIAL_CITA
WHERE estatus_cita LIKE 'Cancelada%';

--RUBRICA (procedimientos)

--43. Citas atendidas y pendientes por atender de un medico por su nombre completo
EXEC sp_CitasMedico 'Alejandro García Ruiz';

--44. Recetas emitidas por un medico por su nombre completo o su cedula
EXEC sp_RecetasMedico 'Alejandro García Ruiz';
EXEC sp_RecetasMedico '10258324';

--45. Historial de citas de un paciente en la bitacora por su id o su nombre completo
EXEC sp_HistorialCitasPaciente @id_paciente = 1;
EXEC sp_HistorialCitasPaciente @nombre = 'María Fernanda López Ruiz';

--46. El paciente ve todas sus citas y su estatus por su id o su nombre completo
EXEC sp_CitasPaciente @id_paciente = 1;
EXEC sp_CitasPaciente @nombre = 'María Fernanda López Ruiz';

--47. Emitir el total a pagar de un ticket (servicios mas medicamentos)
EXEC sp_EmitirTicket 1;
GO
