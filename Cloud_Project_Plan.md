# Plan de Proyecto — VM con interfaz web + MySQL privada en OCI (Terraform)

> Checklist de trazabilidad de **principio a fin** para el Trabajo Final del curso Cloud.
> Marcá cada casilla `- [x]` a medida que avances. Las fases están ordenadas: no saltes adelante
> hasta cerrar la anterior.

**Autor:** Johel Gómez Rojas · **Curso:** Cloud, 4to Trimestre (TEC)
**Objetivo:** Construir con Terraform una infraestructura en OCI donde una VM pública ejecuta una app
web Flask que guarda nombres en una base de datos **MySQL privada** (sin IP pública), accesible solo
por la red interna desde la VM.

---

## Arquitectura esperada

```text
Usuario en Internet
        |
        v
  IP pública de la VM   ──(SSH 22 / HTTP 80 / Flask 5000)
        |
        v
  App web Flask en VM  (subred PÚBLICA 10.0.1.0/24)
        |
        |  conexión privada por red interna (MySQL 3306)
        v
  MySQL DB System      (subred PRIVADA 10.0.2.0/24, sin IP pública)
```

```text
VCN 10.0.0.0/16
├── Internet Gateway ──► Route Table pública ──► Subred pública 10.0.1.0/24 ──► VM (IP pública)
└── NAT Gateway      ──► Route Table privada ──► Subred privada 10.0.2.0/24 ──► MySQL DB System
```

---

## Decisiones bloqueadas (locked decisions)

| Tema | Decisión | Nota |
|---|---|---|
| Motor de BD | **OCI MySQL DB System** (administrado) | Alineado al texto del PDF; sin IP pública |
| Presupuesto | ✅ Cuenta de estudiante con **$300 de créditos** | El MySQL DB System tiene costo/hora, pero entra holgado en el presupuesto |
| VCN | `10.0.0.0/16` | |
| Subred pública (VM) | `10.0.1.0/24` | Route table → Internet Gateway |
| Subred privada (DB) | `10.0.2.0/24` | Route table → NAT Gateway (salida a Internet sin entrada) |
| Shape VM | `VM.Standard.E2.1.Micro` (Always Free) | Alternativa: `VM.Standard.A1.Flex` (ARM, Free) |
| SO de la VM | Ubuntu 22.04 (o Oracle Linux 8) | Ajustar comandos del `userdata` según el SO |
| App | Python **Flask** + `mysql-connector-python` | Sirve formulario y hace INSERT |
| BD lógica | base `nombresdb`, tabla `nombres(id, nombre)` | |
| Puertos VM | 22 (SSH), 80 (HTTP), 5000 (Flask pruebas) | |
| Puerto BD | 3306, **solo** desde `10.0.1.0/24` | |

> **Nota de costo:** con los $300 de créditos podés usar tranquilamente el shape estándar
> (`MySQL.VM.Standard.E3.1.8GB`). Igual conviene hacer `terraform destroy` al terminar el proyecto
> para no gastar créditos de gusto mientras no lo usás.

---

## Fase 0 — Prerrequisitos

- [x] Tener cuenta OCI con **permisos** para crear VCN, Compute y MySQL DB System
- [x] Instalar Terraform y verificar: `terraform -version` (≥ 1.5)
- [x] Recolectar credenciales del provider OCI:
  - [x] `tenancy_ocid`
  - [x] `user_ocid`
  - [x] `fingerprint` (de la API key)
  - [x] `private_key_path` (llave privada de API en formato PEM)
  - [x] `region` (ej. `us-ashburn-1` o `mx-queretaro-1`)
  - [x] `compartment_ocid` (compartment donde se crean los recursos)
- [x] Generar par de llaves SSH para la VM: `ssh-keygen -t rsa -b 4096 -f ~/.ssh/johel -N "" -C "johel"`
- [x] Availability Domain: sin acción manual; Terraform lo detecta con un `data source` (ver Fase 4)
- [ ] (Opcional) `oci setup config` si vas a usar OCI CLI para verificar recursos

---

## Fase 1 — Estructura del proyecto

- [x] Crear la carpeta del proyecto: `lab-vm-db-oci/`
- [ ] Crear los archivos vacíos con esta estructura:

```text
lab-vm-db-oci/
├── provider.tf
├── variables.tf
├── terraform.tfvars        # NO subir a git (contiene secretos)
├── network.tf
├── compute.tf
├── database.tf
├── userdata.tpl
├── outputs.tf
└── app/
    ├── app.py
    ├── requirements.txt
    └── templates/
        └── index.html
```

- [x] Crear `.gitignore` con: `*.tfstate`, `*.tfstate.backup`, `.terraform/`, `terraform.tfvars`, `*.pem`
- [x] Crear `README.md` de onboarding del equipo (apply/destroy lo hace solo Johel)

---

## Fase 2 — Provider y variables

### `provider.tf`
- [x] Declarar el provider `oci`

```hcl
terraform {
  required_version = ">= 1.5.0"
  required_providers {
    oci = {
      source  = "oracle/oci"
      version = "~> 5.0"
    }
  }
}

provider "oci" {
  tenancy_ocid     = var.tenancy_ocid
  user_ocid        = var.user_ocid
  fingerprint      = var.fingerprint
  private_key_path = var.private_key_path
  region           = var.region
}
```

### `variables.tf`
- [x] Declarar todas las variables de entrada

```hcl
variable "tenancy_ocid"     { type = string }
variable "user_ocid"        { type = string }
variable "fingerprint"      { type = string }
variable "private_key_path" { type = string }
variable "region"           { type = string }
variable "compartment_ocid" { type = string }

variable "ssh_public_key" {
  type        = string
  description = "Contenido de la llave pública SSH (~/.ssh/johel.pub)"
}

variable "vm_shape" {
  type    = string
  default = "VM.Standard.E2.1.Micro"
}

variable "db_admin_username" {
  type    = string
  default = "admin"
}

variable "db_admin_password" {
  type      = string
  sensitive = true
}
```

### `terraform.tfvars`
- [x] Rellenar con tus valores reales (⚠️ no compartir)

```hcl
tenancy_ocid     = "ocid1.tenancy.oc1..xxxx"
user_ocid        = "ocid1.user.oc1..xxxx"
fingerprint      = "aa:bb:cc:..."
private_key_path = "~/.oci/oci_api_key.pem"
region           = "us-ashburn-1"
compartment_ocid = "ocid1.compartment.oc1..xxxx"
ssh_public_key   = "ssh-rsa AAAA... user@host"
db_admin_password = "CambiaEstaClaveSegura123!"
```

---

## Fase 3 — Red (`network.tf`)

- [x] **VCN** `10.0.0.0/16`
- [x] **Internet Gateway** (para la subred pública)
- [x] **NAT Gateway** (salida a Internet desde la subred privada, sin entrada)
- [x] **Route table pública** → ruta `0.0.0.0/0` al Internet Gateway
- [x] **Route table privada** → ruta `0.0.0.0/0` al NAT Gateway
- [x] **Subred pública** `10.0.1.0/24` (asigna IP pública, route table pública)
- [x] **Subred privada** `10.0.2.0/24` (prohíbe IP pública, route table privada)
- [x] **Security List pública**: ingress 22, 80, 5000 desde `0.0.0.0/0`; egress all
- [x] **Security List privada**: ingress 3306 **solo** desde `10.0.1.0/24`; egress all

```hcl
resource "oci_core_vcn" "vcn" {
  compartment_id = var.compartment_ocid
  cidr_blocks    = ["10.0.0.0/16"]
  display_name   = "vcn-lab"
  dns_label      = "vcnlab"
}

resource "oci_core_internet_gateway" "igw" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.vcn.id
  display_name   = "igw"
}

resource "oci_core_nat_gateway" "nat" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.vcn.id
  display_name   = "nat"
}

resource "oci_core_route_table" "public_rt" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.vcn.id
  display_name   = "public-rt"
  route_rules {
    destination       = "0.0.0.0/0"
    network_entity_id = oci_core_internet_gateway.igw.id
  }
}

resource "oci_core_route_table" "private_rt" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.vcn.id
  display_name   = "private-rt"
  route_rules {
    destination       = "0.0.0.0/0"
    network_entity_id = oci_core_nat_gateway.nat.id
  }
}

# --- Security List pública: SSH, HTTP, Flask ---
resource "oci_core_security_list" "public_sl" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.vcn.id
  display_name   = "public-sl"

  egress_security_rules {
    destination = "0.0.0.0/0"
    protocol    = "all"
  }

  dynamic "ingress_security_rules" {
    for_each = [22, 80, 5000]
    content {
      protocol = "6" # TCP
      source   = "0.0.0.0/0"
      tcp_options {
        min = ingress_security_rules.value
        max = ingress_security_rules.value
      }
    }
  }
}

# --- Security List privada: SOLO MySQL 3306 desde la subred pública ---
resource "oci_core_security_list" "private_sl" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.vcn.id
  display_name   = "private-sl"

  egress_security_rules {
    destination = "0.0.0.0/0"
    protocol    = "all"
  }

  ingress_security_rules {
    protocol = "6" # TCP
    source   = "10.0.1.0/24"
    tcp_options {
      min = 3306
      max = 3306
    }
  }
}

resource "oci_core_subnet" "public_subnet" {
  compartment_id             = var.compartment_ocid
  vcn_id                     = oci_core_vcn.vcn.id
  cidr_block                 = "10.0.1.0/24"
  display_name               = "public-subnet"
  route_table_id             = oci_core_route_table.public_rt.id
  security_list_ids          = [oci_core_security_list.public_sl.id]
  prohibit_public_ip_on_vnic = false
  dns_label                  = "public"
}

resource "oci_core_subnet" "private_subnet" {
  compartment_id             = var.compartment_ocid
  vcn_id                     = oci_core_vcn.vcn.id
  cidr_block                 = "10.0.2.0/24"
  display_name               = "private-subnet"
  route_table_id             = oci_core_route_table.private_rt.id
  security_list_ids          = [oci_core_security_list.private_sl.id]
  prohibit_public_ip_on_vnic = true
  dns_label                  = "private"
}
```

---

## Fase 4 — Cómputo: VM pública (`compute.tf` + `userdata.tpl`)

- [x] `data` para Availability Domain
- [x] `data` para la imagen del SO (Ubuntu 22.04 / Oracle Linux 8)
- [x] `oci_core_instance` en la subred pública, con IP pública y SSH key (+ `shape_config` por ser Flex)
- [ ] `user_data` generado con `templatefile()` inyectando el host privado de la BD (pendiente: tras la BD)

```hcl
data "oci_identity_availability_domains" "ads" {
  compartment_id = var.tenancy_ocid
}

# Imagen Ubuntu 22.04 (ajustar operating_system si usás Oracle Linux)
data "oci_core_images" "ubuntu" {
  compartment_id           = var.compartment_ocid
  operating_system         = "Canonical Ubuntu"
  operating_system_version = "22.04"
  shape                    = var.vm_shape
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC"
}

resource "oci_core_instance" "web_vm" {
  compartment_id      = var.compartment_ocid
  availability_domain = data.oci_identity_availability_domains.ads.availability_domains[0].name
  shape               = var.vm_shape
  display_name        = "web-vm"

  shape_config {
    ocpus         = 1
    memory_in_gbs = 8
  }

  create_vnic_details {
    subnet_id        = oci_core_subnet.public_subnet.id
    assign_public_ip = true
  }

  source_details {
    source_type = "image"
    source_id   = data.oci_core_images.ubuntu.images[0].id
  }

  metadata = {
    ssh_authorized_keys = join("\n", local.ssh_public_keys)
    user_data = base64encode(templatefile("${path.module}/userdata.tpl", {
      db_host     = oci_mysql_mysql_db_system.db.endpoints[0].ip_address
      db_user     = var.db_admin_username
      db_password = var.db_admin_password
      db_name     = "nombresdb"
    }))
  }
}
```

### `userdata.tpl`  (instala app y arranca Flask)
- [ ] Instala Python, dependencias, copia la app y la levanta; inicializa la BD

```bash
#!/bin/bash
set -e
apt-get update -y
apt-get install -y python3-pip python3-venv mysql-client

mkdir -p /opt/app/templates
cd /opt/app

# --- requirements ---
cat > requirements.txt <<'EOF'
flask
mysql-connector-python
EOF

# --- app.py ---
cat > app.py <<'EOF'
import os
import mysql.connector
from flask import Flask, request, render_template

app = Flask(__name__)

DB = dict(
    host=os.environ["DB_HOST"],
    user=os.environ["DB_USER"],
    password=os.environ["DB_PASSWORD"],
    database=os.environ["DB_NAME"],
)

def init_db():
    cfg = dict(DB); cfg.pop("database")
    conn = mysql.connector.connect(**cfg)
    cur = conn.cursor()
    cur.execute("CREATE DATABASE IF NOT EXISTS nombresdb")
    cur.execute("USE nombresdb")
    cur.execute("CREATE TABLE IF NOT EXISTS nombres (id INT AUTO_INCREMENT PRIMARY KEY, nombre VARCHAR(255))")
    conn.commit(); cur.close(); conn.close()

@app.route("/", methods=["GET", "POST"])
def index():
    mensaje = None
    if request.method == "POST":
        nombre = request.form.get("nombre", "").strip()
        if nombre:
            conn = mysql.connector.connect(**DB)
            cur = conn.cursor()
            cur.execute("INSERT INTO nombres (nombre) VALUES (%s)", (nombre,))
            conn.commit(); cur.close(); conn.close()
            mensaje = f"Nombre '{nombre}' guardado correctamente."
    return render_template("index.html", mensaje=mensaje)

if __name__ == "__main__":
    init_db()
    app.run(host="0.0.0.0", port=80)
EOF

# --- index.html ---
cat > templates/index.html <<'EOF'
<!doctype html>
<html lang="es">
<head><meta charset="utf-8"><title>Registro de nombres</title></head>
<body style="font-family:sans-serif;max-width:480px;margin:40px auto">
  <h1>Registro de nombres</h1>
  <form method="post">
    <input type="text" name="nombre" placeholder="Ingrese un nombre" required>
    <button type="submit">Guardar</button>
  </form>
  {% if mensaje %}<p style="color:green">{{ mensaje }}</p>{% endif %}
</body>
</html>
EOF

# --- dependencias y arranque ---
pip3 install -r requirements.txt

export DB_HOST="${db_host}"
export DB_USER="${db_user}"
export DB_PASSWORD="${db_password}"
export DB_NAME="${db_name}"

# servicio systemd para que sobreviva reinicios
cat > /etc/systemd/system/flaskapp.service <<EOF
[Unit]
Description=Flask App
After=network.target
[Service]
Environment=DB_HOST=${db_host}
Environment=DB_USER=${db_user}
Environment=DB_PASSWORD=${db_password}
Environment=DB_NAME=${db_name}
WorkingDirectory=/opt/app
ExecStart=/usr/bin/python3 /opt/app/app.py
Restart=always
[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now flaskapp.service
```

> Nota: si el SO es Oracle Linux, reemplazá `apt-get` por `dnf` y abrí los puertos en `firewalld`.

---

## Fase 5 — Base de datos: MySQL DB System privado (`database.tf`)

- [ ] `oci_mysql_mysql_db_system` en la **subred privada**, sin IP pública
- [ ] admin user/password desde variables
- [ ] Shape estándar sin problema (cubierto por los $300 de créditos)

```hcl
resource "oci_mysql_mysql_db_system" "db" {
  compartment_id      = var.compartment_ocid
  availability_domain = data.oci_identity_availability_domains.ads.availability_domains[0].name
  subnet_id           = oci_core_subnet.private_subnet.id   # subred PRIVADA
  display_name        = "mysql-db"

  shape_name          = "MySQL.VM.Standard.E3.1.8GB"  # cubierto por los créditos de estudiante
  admin_username      = var.db_admin_username
  admin_password      = var.db_admin_password
  data_storage_size_in_gb = 50

  is_highly_available = false
}
```

> El endpoint privado se referencia con `oci_mysql_mysql_db_system.db.endpoints[0].ip_address`
> (usado en el `user_data` de la VM y en `outputs.tf`).

---

## Fase 6 — Aplicación web (carpeta `app/`)

> El contenido de la app ya está embebido en el `userdata.tpl` (Fase 4). Mantené también una copia
> versionable en `app/` para la entrega.

- [ ] `app/app.py` — Flask con ruta `/` (GET formulario, POST INSERT en `nombres`)
- [ ] `app/requirements.txt` — `flask`, `mysql-connector-python`
- [ ] `app/templates/index.html` — título, campo de texto, botón, mensaje de confirmación

(Mismo código que el embebido en el `userdata.tpl` de la Fase 4.)

---

## Fase 7 — Outputs (`outputs.tf`)

- [ ] IP pública de la VM
- [ ] IP privada (endpoint) de la base de datos

```hcl
output "vm_public_ip" {
  value = oci_core_instance.web_vm.public_ip
}

output "db_private_ip" {
  value = oci_mysql_mysql_db_system.db.endpoints[0].ip_address
}
```

---

## Fase 8 — Despliegue

- [x] `terraform init` — descarga el provider OCI (ya ejecutado)
- [x] `terraform validate` — verifica sintaxis (Success)
- [x] `terraform plan` — revisa recursos a crear (corrido OK durante la construcción)
- [ ] `terraform apply` — crea la infraestructura (confirmar con `yes`) ← falta el despliegue final
- [ ] `terraform output vm_public_ip` — obtené la IP pública
- [ ] Esperar a que el MySQL DB System quede en estado **ACTIVE** (puede tardar varios minutos)

---

## Fase 9 — Validación funcional

- [ ] Abrir en el navegador: `http://<vm_public_ip>` → se ve título + campo + botón
- [ ] Ingresar un nombre y presionar **Guardar** → aparece mensaje de confirmación
- [ ] Conectividad privada desde la VM (por SSH):
  - [ ] `ssh -i ~/.ssh/johel ubuntu@<vm_public_ip>`
  - [ ] `nc -zv <db_private_ip> 3306` → conexión exitosa
  - [ ] `mysql -h <db_private_ip> -u admin -p`
- [ ] Verificar el dato guardado:

```sql
USE nombresdb;
SELECT * FROM nombres;
```

- [ ] Confirmar que la BD **no** es pública:
  - [ ] El DB System no tiene IP pública
  - [ ] Solo responde en la red privada (`10.0.2.x`)
  - [ ] Solo acepta 3306 desde `10.0.1.0/24`

---

## Fase 10 — Evidencias / entregables

- [ ] Código Terraform completo (carpeta `lab-vm-db-oci/`)
- [ ] Archivo con variables utilizadas (`terraform.tfvars` sin secretos sensibles)
- [ ] Captura de la arquitectura desplegada en OCI
- [ ] Captura de la VM con IP pública
- [ ] Captura de la base de datos en subred privada (sin IP pública)
- [ ] Captura de la página web en funcionamiento
- [ ] Captura del formulario **antes** del envío
- [ ] Captura del mensaje de confirmación **después** del envío
- [ ] Evidencia del nombre almacenado en la BD (`SELECT * FROM nombres;`)
- [ ] Evidencia de conectividad privada VM ↔ BD (`nc`/`mysql`)
- [ ] Diagrama simple de la solución
- [ ] Explicación escrita de la arquitectura

---

## Fase 11 — Limpieza (buena práctica)

> Con $300 de créditos no hay urgencia, pero conviene destruir al terminar para no consumir
> créditos mientras el proyecto está parado.

- [ ] `terraform destroy` — elimina toda la infraestructura (confirmar con `yes`)
- [ ] Verificar en la consola OCI que el **MySQL DB System** fue eliminado (es lo que más consume)
- [ ] Verificar que no quedan VCN/Compute/IPs públicas activas

---

## Anexo — Troubleshooting

- **La web no carga:** revisá que la Security List pública permita 80/5000 y que el `firewalld`/`ufw`
  del SO no bloquee; verificá `systemctl status flaskapp`.
- **No conecta a la BD:** confirmá que la Security List privada permite 3306 desde `10.0.1.0/24` y que
  el DB System está **ACTIVE**; probá `nc -zv <db_private_ip> 3306` desde la VM.
- **`user_data` no corrió:** revisá `/var/log/cloud-init-output.log` en la VM.
- **NSG vs Security List:** este plan usa **Security Lists**; si preferís NSGs, asociá los NSG a las
  VNICs en lugar de a la subred.
- **Costo:** la cuenta de estudiante tiene $300 de créditos, suficiente de sobra para este proyecto;
  destruí los recursos al terminar solo para no consumir créditos mientras no lo usás.

---

## Referencias

- Documentación del provider Terraform OCI: `oracle/oci` en Terraform Registry
- Documentación oficial de Oracle Cloud Infrastructure (VCN, Compute, MySQL Database Service)
