import pyodbc

# Datos para conectarse a SQL Server
CADENA = (
    "DRIVER={ODBC Driver 17 for SQL Server};"
    "SERVER=localhost\\SQLEXPRESS;"
    "DATABASE=HospitalDB;"
    "Trusted_Connection=yes;"
)


def conectar():
    # autocommit=True: los SP ya hacen su propio COMMIT y ROLLBACK
    return pyodbc.connect(CADENA, autocommit=True)


def leer_filas(cursor):
    # Convierte el resultado actual del cursor en una lista de diccionarios
    if not cursor.description:
        return []
    columnas = [columna[0] for columna in cursor.description]
    return [dict(zip(columnas, fila)) for fila in cursor.fetchall()]


def consultar(sql, parametros=()):
    # Corre un SELECT o un SP y regresa el primer resultado
    conexion = conectar()
    cursor = conexion.cursor()
    cursor.execute(sql, parametros)
    filas = leer_filas(cursor)
    conexion.close()
    return filas


def consultar_varios(sql, parametros=()):
    # Para los SP que regresan varios SELECT (por ejemplo sp_EmitirTicket)
    conexion = conectar()
    cursor = conexion.cursor()
    cursor.execute(sql, parametros)
    resultados = [leer_filas(cursor)]
    while cursor.nextset():
        resultados.append(leer_filas(cursor))
    conexion.close()
    return resultados


def mensaje_error(error):
    # Deja solo el texto del RAISERROR que mando SQL Server
    texto = str(error.args[1]) if len(error.args) > 1 else str(error)
    # Datos repetidos (UNIQUE): usuario, CURP, correo o cedula que ya existen
    if "UNIQUE KEY" in texto or "duplicate key" in texto:
        return "Ya existe un registro con ese dato (usuario, CURP, correo o cedula)"
    # Datos que no cumplen un CHECK de la tabla
    if "CHECK constraint" in texto:
        return "Algun dato no tiene el formato correcto"
    texto = texto.split("[SQL Server]")[-1]
    texto = texto.split(" (50000)")[0]
    return texto


# Prueba: se corre solo si ejecutas este archivo directo
if __name__ == "__main__":
    for especialidad in consultar("SELECT * FROM V_ESPECIALIDADES"):
        print(especialidad)
