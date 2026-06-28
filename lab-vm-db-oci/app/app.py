import os
import mysql.connector
from flask import Flask, request, render_template

app = Flask(__name__)

# datos de conexion a la BD, los inyecta el userdata por variables de entorno
DB = {
    "host": os.environ["DB_HOST"],
    "user": os.environ["DB_USER"],
    "password": os.environ["DB_PASSWORD"],
    "database": os.environ["DB_NAME"],
}


# crea la base y la tabla si todavia no existen
def init_db():
    cfg = dict(DB)
    cfg.pop("database")  # conectamos sin DB para poder crearla
    conn = mysql.connector.connect(**cfg)
    cur = conn.cursor()
    cur.execute("CREATE DATABASE IF NOT EXISTS nombresdb")
    cur.execute("USE nombresdb")
    cur.execute(
        "CREATE TABLE IF NOT EXISTS nombres (id INT AUTO_INCREMENT PRIMARY KEY, nombre VARCHAR(255))"
    )
    conn.commit()
    cur.close()
    conn.close()


@app.route("/", methods=["GET", "POST"])
def index():
    mensaje = None
    if request.method == "POST":
        nombre = request.form.get("nombre", "").strip()
        if nombre:
            conn = mysql.connector.connect(**DB)
            cur = conn.cursor()
            # %s parametrizado, evita inyeccion SQL
            cur.execute("INSERT INTO nombres (nombre) VALUES (%s)", (nombre,))
            conn.commit()
            cur.close()
            conn.close()
            mensaje = f"Nombre '{nombre}' guardado correctamente"
    return render_template("index.html", mensaje=mensaje)


if __name__ == "__main__":
    init_db()
    app.run(host="0.0.0.0", port=80)
