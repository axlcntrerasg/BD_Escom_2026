from flask import Flask, render_template, request, redirect, url_for, session, flash
from functools import wraps
from datetime import date, datetime, time, timedelta
from decimal import Decimal
import pyodbc
import unicodedata
from db import consultar, consultar_varios, mensaje_error

app = Flask(__name__)
app.secret_key = "hospital_escom_2026"   # Flask la usa para proteger la sesion

ESTATUS = ['Agendada pendiente de pago', 'Pagada pendiente por atender', 'Atendida', 'No acudio',
           'Cancelada paciente', 'Cancelada doctor', 'Cancelada falta de pago']


# ---------------- FORMATOS PARA LAS PAGINAS ----------------

@app.template_filter("fecha")
def formato_fecha(valor):
    if isinstance(valor, (date, datetime)):
        return valor.strftime("%d/%m/%Y")
    return valor or ""


@app.template_filter("fecha_hora")
def formato_fecha_hora(valor):
    if isinstance(valor, datetime):
        return valor.strftime("%d/%m/%Y %H:%M")
    return valor or ""


@app.template_filter("hora")
def formato_hora(valor):
    if isinstance(valor, (time, datetime)):
        return valor.strftime("%H:%M")
    return str(valor)[:5] if valor else ""


@app.template_filter("dinero")
def formato_dinero(valor):
    if isinstance(valor, (int, float, Decimal)):
        return f"${valor:,.2f}"
    return valor or ""


@app.context_processor
def variables_globales():
    # La fecha de hoy esta disponible en todas las paginas
    return {"hoy": date.today()}


def sin_acentos(texto):
    # "María" -> "maria": para buscar sin importar acentos ni mayusculas
    texto = unicodedata.normalize("NFD", texto or "")
    return "".join(letra for letra in texto if unicodedata.category(letra) != "Mn").lower()


def requiere_rol(*roles):
    # Revisa que haya sesion y que el rol este permitido antes de abrir la pagina
    def decorador(funcion):
        @wraps(funcion)
        def revisar(*args, **kwargs):
            if "usuario" not in session:
                return redirect(url_for("login"))
            if session["rol"] not in roles:
                flash("No tienes permiso para entrar a esa pagina", "error")
                return redirect(url_for("inicio"))
            return funcion(*args, **kwargs)
        return revisar
    return decorador


@app.before_request
def actualizar_estatus():
    # Antes de cada pagina: cancela las citas sin pago en 8 horas y marca No acudio las que ya pasaron
    if "usuario" in session and not request.path.startswith("/static"):
        for procedimiento in ("EXEC sp_CancelarFaltaPago", "EXEC sp_ActualizarNoAcudio"):
            try:
                consultar(procedimiento)
            except pyodbc.Error:
                pass


def doctor_actual():
    # Nombre completo y cedula del doctor que inicio sesion
    return consultar("SELECT doctor, cedula_profesional FROM V_DOCTORES WHERE num_empleado = ?",
                     (session["num_empleado"],))[0]


def ejecutar(sql, parametros, exito):
    # Ejecuta un SP que cambia datos y muestra el mensaje de exito o el error de SQL Server
    try:
        resultado = consultar(sql, parametros)
        flash(exito, "ok")
        return resultado
    except pyodbc.Error as error:
        flash(mensaje_error(error), "error")
        return None


# ---------------- SESION ----------------

@app.route("/")
def inicio():
    if "usuario" not in session:
        return redirect(url_for("login"))
    paginas = {
        "Paciente": "citas_paciente",
        "Doctor": "citas_doctor",
        "Recepcionista": "citas_recepcion",
        "Farmaceutico": "inventario",
        "Admin": "panel_admin",
    }
    return redirect(url_for(paginas[session["rol"]]))


@app.route("/login", methods=["GET", "POST"])
def login():
    if request.method == "POST":
        try:
            datos = consultar("EXEC sp_Login ?, ?", (request.form["usuario"], request.form["contrasena"]))
            fila = datos[0]
            # Guardamos en la sesion lo que regresa sp_Login (viene de V_USUARIOS)
            session["usuario"] = fila["username"]
            session["rol"] = fila["rol"]
            session["nombre"] = fila["nombre_completo"]
            session["id_paciente"] = fila["id_paciente"]
            session["num_empleado"] = fila["num_empleado"]
            return redirect(url_for("inicio"))
        except pyodbc.Error as error:
            flash(mensaje_error(error), "error")
    return render_template("login.html")


@app.route("/logout")
def logout():
    session.clear()
    return redirect(url_for("login"))


@app.route("/registro", methods=["GET", "POST"])
def registro():
    if request.method == "POST":
        f = request.form
        try:
            consultar(
                "EXEC sp_RegistrarPaciente ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?",
                (f["usuario"], f["contrasena"], f["nombre"], f["ap_paterno"], f["ap_materno"] or None,
                 f["curp"].upper(), f["fecha_nacimiento"], f["sexo"], f["tipo_sangre"],
                 f["telefono"], f["correo"])
            )
            # Si lo registro la recepcionista, regresa a recepcion
            if session.get("rol") in ("Recepcionista", "Admin"):
                flash("Paciente registrado", "ok")
                return redirect(url_for("inicio"))
            flash("Cuenta creada, ya puedes iniciar sesion", "ok")
            return redirect(url_for("login"))
        except pyodbc.Error as error:
            flash(mensaje_error(error), "error")
    return render_template("registro.html")


@app.route("/especialidades")
def especialidades():
    lista = consultar("SELECT * FROM V_ESPECIALIDADES ORDER BY especialidad")
    return render_template("especialidades.html", especialidades=lista)


# ---------------- PACIENTE ----------------

@app.route("/paciente/citas")
@requiere_rol("Paciente")
def citas_paciente():
    estatus = request.args.get("estatus", "")
    # La funcion fn_PorcentajeReembolso dice cuanto se le devolveria si cancela hoy
    sql = ("SELECT V_CITAS_PACIENTE.*, dbo.fn_PorcentajeReembolso(folio_cita, 'Paciente') AS reembolso_hoy "
           "FROM V_CITAS_PACIENTE WHERE id_paciente = ?")
    parametros = [session["id_paciente"]]
    if estatus:
        sql += " AND estatus = ?"
        parametros.append(estatus)
    citas = consultar(sql + " ORDER BY fecha_cita DESC, hora_cita DESC", parametros)
    total = consultar("SELECT dbo.fn_TotalPagadoPaciente(?) AS total", (session["id_paciente"],))[0]["total"]
    return render_template("paciente/citas.html", citas=citas, estatus=estatus, estatus_lista=ESTATUS, total=total)


@app.route("/paciente/agendar", methods=["GET", "POST"])
@requiere_rol("Paciente")
def agendar_cita():
    if request.method == "POST":
        try:
            datos = consultar(
                "EXEC sp_AgendarCita ?, ?, ?, ?",
                (session["id_paciente"], request.form["doctor"], request.form["fecha"], request.form["hora"])
            )
            flash("Cita agendada. Tienes 8 horas para pagarla.", "ok")
            return redirect(url_for("comprobante", folio=datos[0]["folio_cita"]))
        except pyodbc.Error as error:
            flash(mensaje_error(error), "error")
            return redirect(url_for("agendar_cita", especialidad=request.form.get("especialidad"),
                                    doctor=request.form["doctor"], fecha=request.form["fecha"]))

    # Pasos: 1 especialidad, 2 doctor, 3 fecha, 4 horario libre
    id_especialidad = request.args.get("especialidad", type=int)
    num_doctor = request.args.get("doctor", type=int)
    fecha = request.args.get("fecha", "")
    especialidades = consultar("SELECT * FROM V_ESPECIALIDADES ORDER BY especialidad")
    doctores = []
    doctor = None
    disponibles = []
    if id_especialidad:
        doctores = consultar("SELECT * FROM V_DOCTORES WHERE id_especialidad = ? AND activo = 1 ORDER BY doctor",
                             (id_especialidad,))
    for d in doctores:
        if d["num_empleado"] == num_doctor:
            doctor = d
    if doctor and fecha:
        # Horas ocupadas del doctor ese dia
        ocupadas = consultar(
            "SELECT hora_cita FROM CITA WHERE num_empleado_doctor = ? AND fecha_cita = ? "
            "AND estatus IN ('Agendada pendiente de pago', 'Pagada pendiente por atender')",
            (num_doctor, fecha))
        ocupadas = [fila["hora_cita"].strftime("%H:%M") for fila in ocupadas]
        # Bloques de 30 minutos dentro del horario del doctor
        actual = datetime.combine(date.today(), doctor["hora_entrada"])
        salida = datetime.combine(date.today(), doctor["hora_salida"])
        while actual + timedelta(minutes=30) <= salida:
            hora = actual.strftime("%H:%M")
            if hora not in ocupadas:
                disponibles.append(hora)
            actual += timedelta(minutes=30)
    return render_template("paciente/agendar.html", especialidades=especialidades, doctores=doctores,
                           doctor=doctor, id_especialidad=id_especialidad, num_doctor=num_doctor, fecha=fecha,
                           disponibles=disponibles, fecha_min=date.today() + timedelta(days=2),
                           fecha_max=date.today() + timedelta(days=90))


@app.route("/paciente/comprobante/<int:folio>")
@requiere_rol("Paciente")
def comprobante(folio):
    # Se filtra tambien por id_paciente para que nadie vea el comprobante de otro
    datos = consultar("SELECT * FROM V_COMPROBANTE_CITA WHERE folio_cita = ? AND id_paciente = ?",
                      (folio, session["id_paciente"]))
    if not datos:
        flash("No se encontro la cita", "error")
        return redirect(url_for("citas_paciente"))
    estatus = consultar("SELECT estatus FROM CITA WHERE folio_cita = ?", (folio,))[0]["estatus"]
    return render_template("comprobante.html", cita=datos[0], estatus=estatus)


@app.route("/paciente/pagar/<int:folio>", methods=["GET", "POST"])
@requiere_rol("Paciente")
def pagar_cita(folio):
    datos = consultar("SELECT * FROM V_CITAS_PACIENTE WHERE folio_cita = ? AND id_paciente = ?",
                      (folio, session["id_paciente"]))
    if not datos:
        flash("No se encontro la cita", "error")
        return redirect(url_for("citas_paciente"))
    if request.method == "POST":
        try:
            # El trigger TR_PAGO_CITA pone la cita como pagada y genera el ticket
            ticket = consultar("EXEC sp_PagarCita ?, ?", (folio, request.form["metodo_pago"]))
            flash("Pago registrado. Tu cita quedo pagada pendiente por atender.", "ok")
            return render_template("ticket_cita.html", ticket=ticket[0])
        except pyodbc.Error as error:
            flash(mensaje_error(error), "error")
    return render_template("paciente/pagar.html", cita=datos[0])


@app.route("/paciente/cancelar/<int:folio>", methods=["POST"])
@requiere_rol("Paciente")
def cancelar_cita_paciente(folio):
    try:
        # El trigger TR_CANCELACION aplica la politica 100 / 50 / 0
        datos = consultar("EXEC sp_CancelarCitaPaciente ?, ?, ?",
                          (folio, session["id_paciente"], request.form.get("motivo") or "Cancelada por el paciente"))
        c = datos[0]
        flash(f"Cita {folio} cancelada. Se te devuelve el {c['porcentaje_devolucion']}% "
              f"({formato_dinero(c['monto_devuelto'])}).", "ok")
    except pyodbc.Error as error:
        flash(mensaje_error(error), "error")
    return redirect(url_for("citas_paciente"))


@app.route("/paciente/datos")
@requiere_rol("Paciente")
def datos_paciente():
    datos = consultar("SELECT * FROM V_DATOS_PACIENTE WHERE id_paciente = ?", (session["id_paciente"],))
    return render_template("paciente/datos.html", p=datos[0])


# ---------------- DOCTOR ----------------

@app.route("/doctor/citas")
@requiere_rol("Doctor")
def citas_doctor():
    # Solo las citas pagadas pendientes por atender (las no pagadas y las terminadas no se ven aqui)
    agenda = consultar("SELECT * FROM V_CITAS_PENDIENTES_DOCTOR WHERE num_empleado_doctor = ? "
                       "ORDER BY fecha_cita, hora_cita", (session["num_empleado"],))
    # Pagadas de dias que ya pasaron y no se atendieron (para marcar No acudio)
    pasadas = consultar(
        "SELECT CITA.folio_cita, CITA.fecha_cita, CITA.hora_cita, "
        "PACIENTE.nombre + ' ' + PACIENTE.ap_paterno AS paciente FROM CITA "
        "JOIN PACIENTE ON PACIENTE.id_paciente = CITA.id_paciente "
        "WHERE CITA.num_empleado_doctor = ? AND CITA.estatus = 'Pagada pendiente por atender' "
        "AND CITA.fecha_cita < CAST(GETDATE() AS DATE) ORDER BY CITA.fecha_cita", (session["num_empleado"],))
    return render_template("doctor/citas.html", agenda=agenda, pasadas=pasadas)


@app.route("/doctor/historial")
@requiere_rol("Doctor")
def historial_doctor():
    # Citas que ya terminaron: atendidas, no acudio y canceladas (con su receta)
    estatus = request.args.get("estatus", "")
    sql = "SELECT * FROM V_HISTORIAL_CITAS_DOCTOR WHERE num_empleado_doctor = ?"
    parametros = [session["num_empleado"]]
    if estatus:
        sql += " AND estatus = ?"
        parametros.append(estatus)
    citas = consultar(sql + " ORDER BY fecha_cita DESC, hora_cita DESC", parametros)
    terminadas = ['Atendida', 'No acudio', 'Cancelada paciente', 'Cancelada doctor', 'Cancelada falta de pago']
    return render_template("doctor/historial.html", citas=citas, estatus=estatus, estatus_lista=terminadas)


@app.route("/doctor/atender/<int:folio>", methods=["GET", "POST"])
@requiere_rol("Doctor")
def atender_cita(folio):
    datos = consultar("SELECT * FROM V_CITAS_PENDIENTES_DOCTOR WHERE folio_cita = ? AND num_empleado_doctor = ?",
                      (folio, session["num_empleado"]))
    if not datos:
        flash("La cita no esta pendiente por atender", "error")
        return redirect(url_for("citas_doctor"))
    cita = datos[0]

    if request.method == "POST":
        f = request.form
        try:
            # 1. Historial medico del dia (solo una vez por dia)
            ya_tiene = consultar("SELECT id_historial FROM HISTORIAL_MEDICO WHERE id_paciente = ? "
                                 "AND CAST(fecha AS DATE) = CAST(GETDATE() AS DATE)", (cita["id_paciente"],))
            if not ya_tiene:
                consultar("EXEC sp_RegistrarHistorial ?, ?, ?, ?, ?, ?, ?, ?",
                          (cita["id_paciente"], f["peso"] or None, f["estatura"] or None, f["presion"] or None,
                           f["temperatura"] or None, f["alergias"], f["padecimientos_previos"],
                           f["observaciones_historial"]))
            # 2. Receta (el trigger TR_RECETA marca la cita como Atendida)
            receta = consultar("EXEC sp_GenerarReceta ?, ?, ?, ?, ?",
                               (folio, session["num_empleado"], f["diagnostico"], f["tratamiento"],
                                f["observaciones"] or None))
            folio_receta = receta[0]["folio_receta"]
            # 3. Un registro por cada medicamento
            medicamentos = zip(f.getlist("medicamento"), f.getlist("dosis"), f.getlist("duracion"))
            for medicamento, dosis, duracion in medicamentos:
                if medicamento.strip():
                    consultar("EXEC sp_AgregarMedicamentoReceta ?, ?, ?, ?",
                              (folio_receta, medicamento, dosis, duracion))
            flash("Receta generada y cita marcada como Atendida", "ok")
            return redirect(url_for("ver_receta", folio_receta=folio_receta))
        except pyodbc.Error as error:
            flash(mensaje_error(error), "error")

    paciente = consultar("SELECT * FROM V_DATOS_PACIENTE WHERE id_paciente = ?", (cita["id_paciente"],))[0]
    historial = consultar("SELECT * FROM V_HISTORIAL_MEDICO WHERE id_paciente = ? ORDER BY fecha DESC",
                          (cita["id_paciente"],))
    catalogo = consultar("SELECT nombre, presentacion FROM MEDICAMENTO ORDER BY nombre")
    return render_template("doctor/atender.html", cita=cita, paciente=paciente, historial=historial,
                           catalogo=catalogo)


@app.route("/receta/<int:folio_receta>")
@requiere_rol("Doctor", "Farmaceutico", "Admin")
def ver_receta(folio_receta):
    datos = consultar("SELECT * FROM V_RECETA WHERE folio_receta = ?", (folio_receta,))
    if not datos or (session["rol"] == "Doctor" and datos[0]["num_empleado"] != session["num_empleado"]):
        flash("No se encontro la receta", "error")
        return redirect(url_for("inicio"))
    medicamentos = consultar("SELECT * FROM V_RECETA_MEDICAMENTOS WHERE folio_receta = ?", (folio_receta,))
    return render_template("doctor/receta.html", r=datos[0], medicamentos=medicamentos)


@app.route("/doctor/recetas")
@requiere_rol("Doctor", "Admin")
def recetas_medico():
    # sp_RecetasMedico: recetas emitidas por un medico (por nombre completo o cedula)
    dato = request.args.get("dato", "").strip()
    if session["rol"] == "Doctor":
        # El doctor solo ve sus propias recetas: se busca siempre con su cedula
        dato = consultar("SELECT cedula_profesional FROM V_DOCTORES WHERE num_empleado = ?",
                         (session["num_empleado"],))[0]["cedula_profesional"]
    recetas = {}
    if dato:
        try:
            filas = consultar("EXEC sp_RecetasMedico ?", (dato,))
            # El doctor solo ve sus propias recetas
            if session["rol"] == "Doctor":
                propias = [f for f in filas if f["cedula_profesional"] == doctor_actual()["cedula_profesional"]]
                if filas and not propias:
                    flash("Solo puedes consultar tus propias recetas", "error")
                filas = propias
            for fila in filas:
                # Juntamos los medicamentos de cada receta
                receta = recetas.setdefault(fila["num_receta"], {**fila, "medicamentos": []})
                if fila["medicamento"]:
                    receta["medicamentos"].append(fila)
        except pyodbc.Error as error:
            flash(mensaje_error(error), "error")
    # Buscar una receta en especifico por el nombre del paciente
    paciente = request.args.get("paciente", "").strip()
    lista = list(recetas.values())
    if paciente:
        lista = [r for r in lista if sin_acentos(paciente) in sin_acentos(r["paciente"])]
    return render_template("doctor/recetas.html", recetas=lista, dato=dato, paciente=paciente)


@app.route("/historial_citas")
@requiere_rol("Doctor", "Admin")
def historial_citas():
    # sp_HistorialCitasPaciente: bitacora de las citas del paciente con su diagnostico
    id_paciente = request.args.get("id_paciente", type=int)
    nombre = request.args.get("nombre", "").strip()
    todos = request.args.get("todos") == "1"
    # Pacientes que se pueden consultar (el doctor solo los suyos: los que han tenido cita con el)
    if session["rol"] == "Doctor":
        pacientes = consultar("SELECT DISTINCT V_DATOS_PACIENTE.id_paciente, V_DATOS_PACIENTE.paciente "
                              "FROM V_DATOS_PACIENTE JOIN CITA ON CITA.id_paciente = V_DATOS_PACIENTE.id_paciente "
                              "WHERE CITA.num_empleado_doctor = ?", (session["num_empleado"],))
    else:
        pacientes = consultar("SELECT id_paciente, paciente FROM V_DATOS_PACIENTE")
    opciones = []
    # Si se busco por nombre, se encuentra el paciente sin importar acentos ni mayusculas
    if nombre and not id_paciente:
        opciones = [p for p in pacientes if sin_acentos(nombre) in sin_acentos(p["paciente"])]
        if len(opciones) == 1:
            id_paciente = opciones[0]["id_paciente"]
            opciones = []
        elif not opciones:
            flash("No se encontro ese paciente entre tus pacientes" if session["rol"] == "Doctor"
                  else "No se encontro ese paciente", "error")
    paciente = None
    movimientos = []
    total = 0
    if id_paciente:
        if id_paciente not in [p["id_paciente"] for p in pacientes]:
            flash("Ese paciente no ha tenido citas contigo" if session["rol"] == "Doctor"
                  else "No existe ese paciente", "error")
        else:
            paciente = consultar("SELECT * FROM V_DATOS_PACIENTE WHERE id_paciente = ?", (id_paciente,))[0]
            movimientos = consultar("EXEC sp_HistorialCitasPaciente ?, ?", (id_paciente, None))
            total = len(movimientos)
            if not todos:
                # Resumen: solo el ultimo movimiento de cada cita (su estatus actual)
                ultimo = {}
                for m in movimientos:
                    if m["folio_cita"] not in ultimo or m["id_bitacora"] > ultimo[m["folio_cita"]]["id_bitacora"]:
                        ultimo[m["folio_cita"]] = m
                movimientos = sorted(ultimo.values(), key=lambda m: m["fecha_mov"], reverse=True)
    return render_template("doctor/historial_citas.html", movimientos=movimientos, total=total, todos=todos,
                           paciente=paciente, opciones=opciones, id_paciente=id_paciente or "", nombre=nombre)


@app.route("/doctor/historial/<int:id_paciente>")
@requiere_rol("Doctor")
def historial_medico(id_paciente):
    paciente = consultar("SELECT * FROM V_DATOS_PACIENTE WHERE id_paciente = ?", (id_paciente,))
    historial = consultar("SELECT * FROM V_HISTORIAL_MEDICO WHERE id_paciente = ? ORDER BY fecha DESC", (id_paciente,))
    return render_template("doctor/historial_medico.html", paciente=paciente[0], historial=historial)


@app.route("/doctor/cancelar/<int:folio>", methods=["POST"])
@requiere_rol("Doctor")
def solicitar_cancelacion(folio):
    ejecutar("EXEC sp_SolicitarCancelacionDoctor ?, ?, ?",
             (folio, session["num_empleado"], request.form.get("motivo") or "Sin motivo"),
             "Solicitud enviada. La recepcionista debe aprobarla.")
    return redirect(url_for("citas_doctor"))


@app.route("/no_acudio/<int:folio>", methods=["POST"])
@requiere_rol("Doctor", "Recepcionista")
def marcar_no_acudio(folio):
    ejecutar("EXEC sp_MarcarNoAcudio ?", (folio,), f"La cita {folio} se marco como No acudio")
    return redirect(request.referrer or url_for("inicio"))


# ---------------- RECEPCION ----------------

@app.route("/recepcion/citas")
@requiere_rol("Recepcionista", "Admin")
def citas_recepcion():
    fecha = request.args.get("fecha", "")
    estatus = request.args.get("estatus", "")
    paciente = request.args.get("paciente", "").strip()
    sql = "SELECT * FROM V_CITAS_RECEPCION WHERE 1 = 1"
    parametros = []
    if fecha:
        sql += " AND fecha_cita = ?"
        parametros.append(fecha)
    if estatus:
        sql += " AND estatus = ?"
        parametros.append(estatus)
    if paciente:
        sql += " AND paciente COLLATE Latin1_General_CI_AI LIKE ?"
        parametros.append(f"%{paciente}%")
    citas = consultar(sql + " ORDER BY fecha_cita DESC, hora_cita", parametros)
    return render_template("recepcion/citas.html", citas=citas, fecha=fecha, estatus=estatus,
                           paciente=paciente, estatus_lista=ESTATUS)


@app.route("/recepcion/cancelaciones", methods=["GET", "POST"])
@requiere_rol("Recepcionista", "Admin")
def cancelaciones():
    if request.method == "POST":
        aprobar = 1 if request.form["accion"] == "aprobar" else 0
        ejecutar("EXEC sp_ResolverCancelacion ?, ?, ?",
                 (request.form["id_cancelacion"], session["num_empleado"], aprobar),
                 "Cancelacion aprobada, se devuelve el 100%" if aprobar else "Cancelacion rechazada")
        return redirect(url_for("cancelaciones"))
    lista = consultar("SELECT * FROM V_CANCELACIONES ORDER BY CASE WHEN estado = 'Pendiente' THEN 0 ELSE 1 END, "
                      "fecha_solicitud DESC")
    return render_template("recepcion/cancelaciones.html", cancelaciones=lista)


@app.route("/recepcion/doctores")
@requiere_rol("Recepcionista", "Admin")
def doctores():
    lista = consultar("SELECT V_DOCTORES.*, V_USUARIOS.id_usuario FROM V_DOCTORES "
                      "JOIN V_USUARIOS ON V_USUARIOS.num_empleado = V_DOCTORES.num_empleado "
                      "ORDER BY V_DOCTORES.especialidad, V_DOCTORES.doctor")
    return render_template("recepcion/doctores.html", doctores=lista)


@app.route("/recepcion/empleado_nuevo", methods=["GET", "POST"])
@requiere_rol("Recepcionista", "Admin")
def empleado_nuevo():
    f = request.form
    if request.method == "POST":
        es_doctor = f["rol"] == "Doctor"
        try:
            consultar(
                "EXEC sp_AltaEmpleado ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?",
                (f["usuario"], f["contrasena"], f["rol"], f["nombre"], f["ap_paterno"], f["ap_materno"] or None,
                 f["curp"].upper(), f["telefono"], f["correo"],
                 f["cedula"] if es_doctor else None,
                 f["id_especialidad"] if es_doctor else None,
                 f["id_consultorio"] if es_doctor else None,
                 f["hora_entrada"] if es_doctor else None,
                 f["hora_salida"] if es_doctor else None))
            flash(f"{f['rol']} dado de alta", "ok")
            return redirect(url_for("doctores") if es_doctor else url_for("usuarios"))
        except pyodbc.Error as error:
            flash(mensaje_error(error), "error")
    especialidades = consultar("SELECT * FROM V_ESPECIALIDADES ORDER BY especialidad")
    consultorios = consultar("SELECT id_consultorio, numero, piso FROM CONSULTORIO ORDER BY numero")
    return render_template("recepcion/empleado_nuevo.html", f=f, especialidades=especialidades,
                           consultorios=consultorios, roles=["Doctor", "Recepcionista", "Farmaceutico"])


@app.route("/baja/<int:id_usuario>", methods=["POST"])
@requiere_rol("Recepcionista", "Admin")
def baja_usuario(id_usuario):
    # sp_BajaUsuario no borra: desactiva, y no deja si tiene citas pendientes
    ejecutar("EXEC sp_BajaUsuario ?", (id_usuario,), "Usuario dado de baja (no se borro su historial)")
    return redirect(request.referrer or url_for("inicio"))


@app.route("/recepcion/usuarios")
@requiere_rol("Recepcionista", "Admin")
def usuarios():
    buscar = request.args.get("buscar", "").strip()
    sql = "SELECT * FROM V_USUARIOS"
    parametros = []
    if buscar:
        sql += " WHERE username LIKE ? OR nombre_completo COLLATE Latin1_General_CI_AI LIKE ?"
        parametros = [f"%{buscar}%", f"%{buscar}%"]
    lista = consultar(sql + " ORDER BY rol, nombre_completo", parametros)
    return render_template("recepcion/usuarios.html", usuarios=lista, buscar=buscar)


@app.route("/citas_medico")
@requiere_rol("Doctor", "Recepcionista", "Admin")
def citas_medico():
    # sp_CitasMedico: pasando el nombre completo del doctor (atendidas y pendientes por atender)
    nombre = request.args.get("nombre", "").strip()
    if session["rol"] == "Doctor":
        # El doctor solo ve sus propias citas: se busca siempre con su nombre completo
        nombre = consultar("SELECT doctor FROM V_DOCTORES WHERE num_empleado = ?",
                           (session["num_empleado"],))[0]["doctor"]
    citas = []
    if nombre:
        try:
            citas = consultar("EXEC sp_CitasMedico ?", (nombre,))
            # El doctor solo ve sus propias citas
            if session["rol"] == "Doctor":
                propias = [c for c in citas if c["doctor"] == doctor_actual()["doctor"]]
                if citas and not propias:
                    flash("Solo puedes consultar tus propias citas", "error")
                citas = propias
        except pyodbc.Error as error:
            flash(mensaje_error(error), "error")
    # Filtro: atendidas, pendientes por atender o las dos (como pide la rubrica)
    estatus = request.args.get("estatus", "Atendida" if session["rol"] == "Doctor" else "")
    if estatus:
        citas = [c for c in citas if c["estatus"] == estatus]
    medicos = consultar("SELECT doctor FROM V_DOCTORES ORDER BY doctor")
    return render_template("recepcion/citas_medico.html", citas=citas, nombre=nombre, medicos=medicos, estatus=estatus)


@app.route("/recepcion/historial_paciente")
@requiere_rol("Recepcionista", "Admin")
def historial_paciente():
    # sp_CitasPaciente: todas las citas de un paciente (por id o nombre completo)
    id_paciente = request.args.get("id_paciente", type=int)
    nombre = request.args.get("nombre", "").strip()
    citas = []
    if id_paciente or nombre:
        citas = consultar("EXEC sp_CitasPaciente ?, ?", (id_paciente, nombre or None))
    return render_template("recepcion/historial_paciente.html", citas=citas,
                           id_paciente=id_paciente or "", nombre=nombre)


@app.route("/bitacora")
@requiere_rol("Recepcionista", "Admin")
def bitacora():
    folio = request.args.get("folio", type=int)
    if folio:
        movimientos = consultar("SELECT * FROM V_BITACORA_CITAS WHERE folio_cita = ? ORDER BY fecha_mov", (folio,))
    else:
        movimientos = consultar("SELECT * FROM V_BITACORA_CITAS ORDER BY fecha_mov DESC")
    return render_template("recepcion/bitacora.html", movimientos=movimientos, folio=folio or "")


# ---------------- TICKETS (SERVICIOS Y FARMACIA) ----------------

@app.route("/caja", methods=["GET", "POST"])
@requiere_rol("Recepcionista", "Farmaceutico", "Admin")
def tickets():
    if request.method == "POST":
        if not session.get("num_empleado"):
            flash("El administrador no es empleado: el ticket lo abre la recepcionista o el farmaceutico", "error")
            return redirect(url_for("tickets"))
        datos = ejecutar("EXEC sp_CrearTicket ?, ?, ?, ?",
                         (session["num_empleado"], request.form.get("id_paciente") or None,
                          request.form.get("nombre_cliente") or None, request.form["metodo_pago"]),
                         "Ticket creado, agrega los servicios o medicamentos")
        if datos:
            return redirect(url_for("ticket", id_ticket=datos[0]["id_ticket"]))
    lista = consultar("SELECT * FROM V_TICKETS ORDER BY fecha DESC")
    pacientes = consultar("SELECT id_paciente, paciente FROM V_DATOS_PACIENTE ORDER BY paciente")
    return render_template("caja/tickets.html", tickets=lista, pacientes=pacientes)


@app.route("/caja/ticket/<int:id_ticket>", methods=["GET", "POST"])
@requiere_rol("Recepcionista", "Farmaceutico", "Admin")
def ticket(id_ticket):
    if request.method == "POST":
        accion = request.form["accion"]
        if accion == "servicio":
            ejecutar("EXEC sp_AgregarServicioTicket ?, ?, ?",
                     (id_ticket, request.form["id_servicio"], request.form["cantidad"]), "Servicio agregado")
        elif accion == "medicamento":
            ejecutar("EXEC sp_AgregarMedicamentoTicket ?, ?, ?",
                     (id_ticket, request.form["id_medicamento"], request.form["cantidad"]), "Medicamento agregado")
        elif accion == "devolver":
            ejecutar("EXEC sp_DevolverMedicamento ?, ?",
                     (id_ticket, request.form["id_medicamento"]), "Medicamento devuelto al inventario")
        return redirect(url_for("ticket", id_ticket=id_ticket))
    try:
        # sp_EmitirTicket regresa 3 resultados: encabezado, detalle y totales (con las funciones)
        encabezado, detalle, totales = consultar_varios("EXEC sp_EmitirTicket ?", (id_ticket,))
    except pyodbc.Error as error:
        flash(mensaje_error(error), "error")
        return redirect(url_for("tickets"))
    vendidos = consultar("SELECT PAGO_MEDICAMENTO.id_medicamento, MEDICAMENTO.nombre, MEDICAMENTO.presentacion "
                         "FROM PAGO_MEDICAMENTO JOIN MEDICAMENTO ON MEDICAMENTO.id_medicamento = PAGO_MEDICAMENTO.id_medicamento "
                         "WHERE PAGO_MEDICAMENTO.id_ticket = ?", (id_ticket,))
    servicios = consultar("SELECT * FROM SERVICIO ORDER BY nombre")
    medicamentos = consultar("SELECT * FROM V_INVENTARIO WHERE stock > 0 ORDER BY nombre")
    return render_template("caja/ticket.html", t=encabezado[0], detalle=detalle, totales=totales[0],
                           servicios=servicios, medicamentos=medicamentos, vendidos=vendidos)


# ---------------- FARMACIA ----------------

@app.route("/farmacia", methods=["GET", "POST"])
@requiere_rol("Farmaceutico", "Admin")
def inventario():
    if request.method == "POST":
        ejecutar("EXEC sp_SurtirMedicamento ?, ?", (request.form["id_medicamento"], request.form["cantidad"]),
                 "Inventario surtido")
        return redirect(url_for("inventario"))
    medicamentos = consultar("SELECT * FROM V_INVENTARIO ORDER BY nombre")
    bajo_minimo = consultar("SELECT * FROM dbo.fn_MedicamentosBajoMinimo(20)")
    return render_template("caja/inventario.html", medicamentos=medicamentos, bajo_minimo=bajo_minimo)


@app.route("/farmacia/recetas")
@requiere_rol("Farmaceutico", "Admin")
def recetas_farmacia():
    folio = request.args.get("folio", type=int)
    paciente = request.args.get("paciente", "").strip()
    medicamentos = []
    if folio:
        medicamentos = consultar("SELECT * FROM V_RECETA_MEDICAMENTOS WHERE folio_receta = ?", (folio,))
    elif paciente:
        medicamentos = consultar("SELECT * FROM V_RECETA_MEDICAMENTOS WHERE paciente COLLATE Latin1_General_CI_AI LIKE ? ORDER BY fecha DESC",
                                 (f"%{paciente}%",))
    return render_template("caja/recetas.html", medicamentos=medicamentos, folio=folio or "", paciente=paciente)


# ---------------- ADMIN ----------------

@app.route("/admin")
@requiere_rol("Admin")
def panel_admin():
    resumen = {
        "usuarios": consultar("SELECT COUNT(*) AS n FROM USUARIO WHERE activo = 1")[0]["n"],
        "citas": consultar("SELECT COUNT(*) AS n FROM CITA")[0]["n"],
        "pendientes": consultar("SELECT COUNT(*) AS n FROM CANCELACION WHERE estado = 'Pendiente'")[0]["n"],
        "vendido": consultar("SELECT ISNULL(SUM(total), 0) AS n FROM TICKET")[0]["n"],
    }
    return render_template("admin.html", resumen=resumen)


if __name__ == "__main__":
    app.run(debug=True)
