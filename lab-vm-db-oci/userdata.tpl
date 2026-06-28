#!/bin/bash 
# Le dice a la VM "esto es un script de bash"
# tiene que ser la PRIMERA linea

# set -e = si cualquier comando falla, corta el script ahi mismo (no sigue arrastrando errores)
set -e

# 1) instalar paquetes del sistema 

# retry: reintenta un comando hasta 30 veces (cada 10s), para esperar a que el apt
# automatico del arranque suelte el lock en vez de fallar al toque
retry() {
  for i in $(seq 1 30); do
    if "$@"; then return 0; fi
    echo "apt ocupado (lock), reintento $i/30 en 10s"
    sleep 10
  done
  return 1
}

# refresca la lista de paquetes disponibles
retry apt-get update -y   

# pip (libs python), cliente mysql y nc (para probar la DB)
retry apt-get install -y python3-pip mysql-client netcat-openbsd

# abrir el puerto 80 en el firewall del SO: las imagenes de OCI bloquean todo menos SSH por iptables
# (hay que abrirlo en los DOS lados: security list de OCI Y este firewall interno)
iptables -I INPUT -p tcp --dport 80 -j ACCEPT
netfilter-persistent save || true  

# 2) escribir los archivos de la app dentro de la VM 

# carpeta de la app + subcarpeta templates (ahi va el html)
mkdir -p /opt/app/templates  

# "cat > archivo <<'FIN' ... FIN" escribe todo lo que hay entre los marcadores dentro del archivo
# el hueco app_py lo rellena Terraform con el contenido real de app/app.py
cat > /opt/app/app.py <<'PYEOF'
${app_py}
PYEOF

# idem con el html del formulario
cat > /opt/app/templates/index.html <<'HTMLEOF'
${index_html}
HTMLEOF

# idem con la lista de dependencias
cat > /opt/app/requirements.txt <<'REQEOF'
${requirements}
REQEOF

# 3) instalar las dependencias de python (flask, mysql-connector) 

pip3 install -r /opt/app/requirements.txt

# 4) crear un servicio systemd para que la app corra sola
# systemd la levanta al arrancar y la reinicia si se cae (sirve mientras la DB termina de estar lista)

# las lineas Environment= son las variables que la app lee para conectarse a la DB
# (Terraform rellena db_host / db_user / db_password / db_name con los valores reales)
# Restart=always + RestartSec=10: si la app falla (ej. la DB aun no esta lista), reintenta cada 10s

cat > /etc/systemd/system/flaskapp.service <<'UNITEOF'
[Unit]
Description=Flask App
After=network.target

[Service]
Environment="DB_HOST=${db_host}"
Environment="DB_USER=${db_user}"
Environment="DB_PASSWORD=${db_password}"
Environment="DB_NAME=${db_name}"
WorkingDirectory=/opt/app
ExecStart=/usr/bin/python3 /opt/app/app.py
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
UNITEOF

# 5) activar y arrancar el servicio

systemctl daemon-reload # que systemd cargue el nuevo servicio
systemctl enable --now flaskapp.service  # enable = arranca siempre al bootear; --now = inicialo ya


# que hace este archivo: la VM lo corre SOLA al arrancar (cloud-init): instala todo y levanta la app
# es un template (.tpl): los huecos los rellena Terraform con datos reales (ej. la IP de la DB)