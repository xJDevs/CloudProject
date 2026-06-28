# Reporte Escrito — Implementación de una VM con interfaz web y base de datos privada en OCI usando Terraform

**Autor:** Johel Gómez Rojas
**Curso:** Cloud — 4to Trimestre (TEC)
**Proyecto:** Trabajo Final
**Fecha de inicio:** 23 de junio de 2026

---

## 1. Introducción

Este reporte documenta el proceso de implementación de una arquitectura en la nube de **Oracle Cloud
Infrastructure (OCI)**, desplegada de forma automatizada mediante **Terraform** (Infraestructura como
Código). La solución consiste en una máquina virtual (VM) con acceso público que ejecuta una aplicación
web, conectada de forma **privada** a una base de datos MySQL que no está expuesta a Internet.

El documento se escribe como una **bitácora**: cada paso ejecutado se registra con qué se hizo, por qué
se hizo y la evidencia correspondiente (capturas de pantalla).

## 2. Objetivos

### Objetivo general
Construir con Terraform una infraestructura en OCI donde una máquina virtual pública ejecute una
aplicación web que almacene datos en una base de datos privada.

### Objetivos específicos
- Comprender la diferencia entre una subred pública y una subred privada.
- Implementar infraestructura en OCI mediante Terraform.
- Configurar una VM con acceso desde Internet.
- Configurar una base de datos privada sin exposición pública.
- Implementar una aplicación web sencilla conectada a la base de datos.
- Verificar el almacenamiento de datos enviados desde una página web.

## 3. Arquitectura de la solución

```text
Usuario en Internet
        |
        v
  IP pública de la VM   (SSH 22 / HTTP 80 / Flask 5000)
        |
        v
  App web Flask en VM  (subred PÚBLICA 10.0.1.0/24)
        |
        |  conexión privada por red interna (MySQL 3306)
        v
  MySQL DB System      (subred PRIVADA 10.0.2.0/24, sin IP pública)
```

**Componentes principales:**
- 1 VCN (red virtual) `10.0.0.0/16`
- 1 subred pública `10.0.1.0/24` (VM con IP pública)
- 1 subred privada `10.0.2.0/24` (base de datos MySQL)
- Internet Gateway (entrada a la subred pública) y NAT Gateway (salida de la subred privada)
- 1 Compute Instance (VM) con aplicación web Flask
- 1 MySQL DB System (base de datos administrada, privada)

## 4. Herramientas y prerrequisitos

| Herramienta / Recurso | Estado | Detalle |
|---|---|---|
| Cuenta OCI con permisos | ✅ | Cuenta de estudiante con $300 de créditos |
| Terraform instalado | ✅ | Versión `v1.15.6` |
| Acceso a la consola web de OCI | ✅ | Vía navegador |
| Credenciales de API para Terraform | ✅ Completado | Ver sección 5.1 |
| Par de llaves SSH para la VM | ✅ Completado | Ver sección 5.2 |

---

## 5. Desarrollo (bitácora)

### 5.1 Configuración de credenciales de acceso para Terraform (API key)

**¿Qué es y por qué?**
Terraform necesita autenticarse ante OCI para poder crear recursos en nombre del usuario. Como no es
una persona, no usa usuario y contraseña, sino una **llave de API** (par de llaves criptográficas:
una privada que queda en la computadora y una pública que se registra en OCI). OCI usa la llave pública
para verificar que las peticiones firmadas con la privada provienen realmente del usuario.

**Qué representa cada una de las 6 credenciales:**

Un **OCID** (Oracle Cloud Identifier) es el identificador único y global que OCI asigna a cada recurso.

| Credencial | Qué es y para qué sirve |
|---|---|
| `tenancy_ocid` | OCID de la **tenancy**: la cuenta raíz de la organización en OCI, el contenedor maestro de todos los recursos. |
| `user_ocid` | OCID del **usuario** con el que Terraform se autentica (el dueño de la API key). |
| `fingerprint` | **Huella digital** de la API key; OCI la usa para identificar cuál de las llaves registradas se está usando. |
| `private_key_path` | **Ruta del archivo** de la llave privada `.pem` en el equipo; Terraform firma cada petición con ella. |
| `region` | **Región geográfica** de OCI donde se crean los recursos (ej. `us-ashburn-1`), es decir, el datacenter físico. |
| `compartment_ocid` | OCID del **compartment** (carpeta lógica) donde se agrupan los recursos del proyecto. |

**Procedimiento (vía consola web de OCI):**
1. Iniciar sesión en la consola de OCI.
2. Ícono de perfil (arriba a la derecha) → **My profile**.
3. Menú izquierdo → **API keys** → botón **Add API key**.
4. Seleccionar **Generate API key pair** (Generar par de llaves).
5. **Download private key** y guardar el archivo `.pem` en una ubicación segura.
6. Hacer clic en **Add**.
7. OCI muestra el cuadro **Configuration file preview**, del cual se obtienen las credenciales:
   `tenancy_ocid`, `user_ocid`, `fingerprint` y `region`.

> 📸 **Captura pendiente:** pantalla "Add API key" con la opción "Generate API key pair".
> 📸 **Captura pendiente:** cuadro "Configuration file preview" con los datos (ocultar/parcializar los OCID sensibles).

**Credenciales recolectadas:**

| Variable | Valor | De dónde se obtuvo |
|---|---|---|
| `tenancy_ocid` | ✅ Obtenido | Configuration file preview |
| `user_ocid` | ✅ Obtenido | Configuration file preview |
| `fingerprint` | ✅ Obtenido | Configuration file preview |
| `region` | ✅ Obtenido | Configuration file preview |
| `private_key_path` | ✅ Llave privada `.pem` descargada | Botón "Download private key" |
| `compartment_ocid` | ✅ Obtenido | Identity → Compartments |

> Por seguridad, los valores reales de los OCID y la llave privada **no se incluyen** en este reporte;
> se almacenan localmente y se cargan en el archivo `terraform.tfvars` (excluido del control de versiones).

### 5.2 Generación de la llave SSH para acceso a la VM

**¿Qué es y por qué?**
Es **distinta** de la API key. La llave SSH permite que el administrador ingrese por terminal a la
máquina virtual una vez creada, para administrarla y verificar la conectividad con la base de datos.
También es un par de llaves: la **pública** se inyecta en la VM al crearla (vía Terraform) y la
**privada** se conserva en la computadora del usuario.

> **Nota:** cada integrante genera su propia llave SSH; la de Johel se llama `johel`.

**Procedimiento (Terminal de macOS):**
```bash
ssh-keygen -t rsa -b 4096 -f ~/.ssh/johel -N "" -C "johel"
```

**Desglose del comando, parte por parte:**

| Parte | Significado / función |
|---|---|
| `ssh-keygen` | Herramienta que genera pares de llaves SSH. |
| `-t rsa` | `-t` = *type* (tipo). `rsa` = algoritmo criptográfico RSA. |
| `-b 4096` | `-b` = *bits* (longitud de la llave). 4096 bits = mayor seguridad. |
| `-f ~/.ssh/johel` | `-f` = *file*. Ruta y nombre del archivo de salida de la llave. |
| `-N ""` | `-N` = *new passphrase*. Vacío = la llave se usa sin contraseña. |
| `-C "johel"` | `-C` = *comment*. Etiqueta que identifica la llave (el nombre del dueño). |

Genera dos archivos:
- `~/.ssh/johel` → llave privada (se conserva localmente, no se comparte).
- `~/.ssh/johel.pub` → llave pública (su contenido se carga en la variable `ssh_public_key`).

> 📸 Captura pendiente: ejecución del comando y archivos generados.

---

### 5.3 Estructura del proyecto y archivo `provider.tf`

El código de Terraform se organiza en la carpeta `lab-vm-db-oci/`, con un archivo por cada parte de la
infraestructura (red, cómputo, base de datos, etc.). Se construye **archivo por archivo**.

El primer archivo es **`provider.tf`**, que le indica a Terraform **con qué nube hablar** y **cómo
conectarse**. Contiene dos bloques:

- **Bloque `terraform { ... }`**: declara qué *provider* (plugin) se usa y su versión. El provider es
  `oracle/oci`. Al ejecutar `terraform init`, Terraform descarga ese plugin automáticamente.
- **Bloque `provider "oci" { ... }`**: configura la conexión a la cuenta usando las 6 credenciales de
  la sección 5.1. Cada campo toma su valor de una variable (`var.<nombre>`) definida en `variables.tf`
  y rellenada en `terraform.tfvars`.

| Elemento | Función |
|---|---|
| `required_version` | Versión mínima de Terraform soportada (`>= 1.5.0`) |
| `required_providers.oci.source` | De dónde se descarga el provider (`oracle/oci`) |
| `required_providers.oci.version` | Versión del provider (`~> 5.0` = serie 5.x) |
| `tenancy_ocid`, `user_ocid`, `fingerprint`, `private_key_path`, `region` | Credenciales de autenticación (ver 5.1) |

> 📸 Captura pendiente: archivo `provider.tf` en el editor.

**Archivo `variables.tf` — declaración de variables**

`variables.tf` *declara* (no asigna) las variables que usa el proyecto; es como la lista de "campos a
rellenar". Los valores reales se ponen aparte, en `terraform.tfvars`. Cada variable se define con un
bloque `variable "<nombre>" { ... }`.

| Atributo | Función |
|---|---|
| `type = string` | Tipo de dato esperado (texto) |
| `default = "..."` | Valor por defecto; si existe, la variable es opcional |
| `sensitive = true` | Oculta el valor en la salida y los logs de Terraform |

Variables declaradas:
- Credenciales del provider: `tenancy_ocid`, `user_ocid`, `fingerprint`, `private_key_path`, `region`.
- `compartment_ocid`: compartment donde se crean los recursos.
- `vm_shape`: tamaño de la VM (por defecto `VM.Standard.E5.Flex`; ver la justificación abajo).
- `db_admin_username` / `db_admin_password`: usuario y clave del MySQL (la clave es `sensitive`).

> Las llaves públicas SSH **ya no son variable**: se movieron al archivo `ssh_keys.tf` (que sí se sube a git).

> 📸 Captura pendiente: archivo `variables.tf` en el editor.

**Elección del shape de la VM: `VM.Standard.E5.Flex`**

Se eligió un shape **Flex** (`VM.Standard.E5.Flex`, x86/AMD) en lugar de uno fijo, con fines de
**aprendizaje**: los shapes Flex obligan a **declarar explícitamente** los recursos de cómputo mediante un
bloque `shape_config { ocpus, memory_in_gbs }`, lo que permite practicar la **selección puntual** de CPU
y RAM. Se configuró con **1 OCPU y 8 GB de RAM**, de sobra para una app Flask liviana. El costo queda
cubierto por los $300 de créditos.

Alternativas consideradas:
- `VM.Standard.E2.1.Micro` (fijo, Always Free, 1 OCPU / 1 GB): la opción gratuita y más simple, pero al
  ser un shape fijo **no** requiere declarar recursos, así que no aporta al objetivo de aprendizaje.
- `VM.Standard.A1.Flex` (ARM, Always Free hasta 4 OCPU / 24 GB): también es Flex y gratuita, pero es ARM
  y la capacidad gratuita suele estar agotada (posible error "out of host capacity").

> Como el data source de la imagen filtra por `shape`, al cambiar el shape Terraform trae automáticamente
> una imagen compatible (x86 o ARM) sin tocar nada más.

**Archivo `terraform.tfvars` — valores reales de las variables**

`terraform.tfvars` contiene los valores concretos que rellenan las variables declaradas en
`variables.tf` (las 6 credenciales y la clave del MySQL). Es un archivo
**privado**: no se comparte ni se sube a repositorios.

La mayoría de los valores se copian del "Configuration file preview" de OCI. El `private_key_path` es la
ruta del archivo `.pem` de la API key descargado de la consola.

Aparte, la **llave pública SSH** (que va en `ssh_keys.tf`, **no** en el tfvars) se obtiene con este comando:

```bash
cat ~/.ssh/johel.pub
```

**Desglose del comando, parte por parte:**

| Parte | Significado / función |
|---|---|
| `cat` | Muestra en pantalla el contenido de un archivo (viene de *concatenate*) |
| `~` | Atajo a la carpeta personal del usuario (ej. `/Users/johel`) |
| `.ssh` | Carpeta oculta donde se guardan las llaves SSH |
| `johel.pub` | Archivo de la llave **pública** (extensión `.pub`); la privada va sin `.pub` |

La salida es una sola línea que empieza con `ssh-rsa` y termina con la etiqueta `johel`; se
copia completa y se pega en la lista `ssh_public_keys` de `ssh_keys.tf`.

> 📸 Captura pendiente: ejecución de `cat ~/.ssh/johel.pub` mostrando la llave pública.
> Por seguridad, los valores reales del `terraform.tfvars` no se incluyen en este reporte.

**Variables personales vs. compartidas (trabajo en equipo)**

En este proyecto **cada integrante tiene su propia cuenta de OCI** (trial de $300 cada uno), así que
**cada uno despliega su propia copia** del proyecto en su propia tenancy y región. Eso define qué se
comparte y qué no:

| Qué | Personal o compartido | Por qué |
|---|---|---|
| Código `.tf` (incluido `ssh_keys.tf`) | **Compartido** (git) | Todos clonan y usan el mismo código |
| Todo el `terraform.tfvars` (`user_ocid`, `fingerprint`, `private_key_path`, `tenancy_ocid`, `compartment_ocid`, `region`, `db_admin_password`) | **Personal** | Cada uno usa los valores de **su propia cuenta**: despliega en su tenancy y región |
| Defaults `vm_shape`, `db_admin_username` | En el código (iguales para todos) | Forman parte del código compartido, salvo que alguien los sobreescriba |

Como las cuentas son **separadas**, los deployments son **independientes**: no hay conflictos de estado
entre integrantes ni necesidad de un estado remoto compartido. Cada quien aplica y destruye su propia
copia sin afectar a los demás.

---

### 5.4 Definición de la red (`network.tf`)

**Sintaxis general de un `resource` en Terraform**

A partir de aquí se crean *recursos*: los componentes reales de la infraestructura. Todos los recursos
de Terraform —de OCI o de cualquier proveedor— siguen la misma gramática:

```hcl
resource "tipo_del_recurso" "nombre_interno" {
  argumento = valor
}
```

- `tipo_del_recurso`: lo define el proveedor (ej. `oci_core_vcn`); no se inventa.
- `nombre_interno`: apodo elegido por el usuario para referenciar el recurso desde otros archivos
  (ej. `oci_core_vcn.vcn.id`).
- `argumento = valor`: los campos de configuración del recurso.

Esta estructura aplica a **cualquier** recurso de infraestructura que se cree (red, cómputo, base de
datos, etc.).

**¿Cómo se sabe qué argumentos lleva cada recurso?**

La fuente oficial es el **Terraform Registry** (`registry.terraform.io/providers/oracle/oci/latest/docs`).
En la página de cada recurso (ej. `core_vcn`) se listan:
- **Argument Reference**: los argumentos, marcados como *Required* (obligatorios) u *Optional* (opcionales).
- **Attributes Reference**: los valores que el recurso exporta (ej. `id`, `ip_address`) para usarlos en
  otros recursos.

Como apoyo, `terraform validate` y `terraform plan` avisan si falta un argumento obligatorio o si hay
uno mal escrito, y la extensión de Terraform del editor autocompleta y muestra la documentación inline.

**Conceptos de red usados**

- **CIDR (`cidr_blocks`)**: notación para definir un rango de direcciones IP, con el formato
  `IP_base/prefijo`. El prefijo indica cuántos bits quedan fijos. Por ejemplo, `10.0.0.0/16` fija los
  primeros 16 bits (`10.0`) y deja libres los otros 16, dando ~65.000 direcciones privadas dentro de la
  red. Las subredes usan rangos más chicos dentro de ese bloque (ej. `10.0.1.0/24` = 256 direcciones).
- **`dns_label`**: etiqueta corta (alfanumérica, sin espacios ni guiones) que OCI usa para construir
  nombres DNS internos de la red y sus recursos, de modo que dentro de la VCN puedan ubicarse por nombre
  además de por IP.

**Anatomía del direccionamiento de la red**

Una dirección IPv4 tiene 4 octetos: `A.B.C.D`. En el esquema del proyecto:

```text
10  .  0  .  1  .  5
└──┬───┘   │     │
   │       │     └─ host: la máquina concreta (la VM, la base de datos…)
   │       └─ subred: identifica cada subred dentro de la VCN
   └─ VCN: fijo para toda la red (por el /16)
```

- **VCN `10.0.0.0/16`**: el `/16` fija los primeros **2 octetos** (`10.0`). El rango va de `10.0.0.0` a
  `10.0.255.255` = **65.536 direcciones** (2^16).
- **Subred `/24`**: fija los primeros **3 octetos** (ej. `10.0.1`). Da **256 direcciones** (2^8), de
  `10.0.1.0` a `10.0.1.255`.
  - **Tercer octeto** = identifica la subred: `10.0.1.x` → pública, `10.0.2.x` → privada.
  - **Cuarto octeto** = el host (la máquina individual dentro de la subred).

**Direcciones reservadas por subred (por qué los hosts no empiezan en `.0`):** en **OCI**, cada subred
reserva **3 direcciones**: la **primera** (`.0`, dirección de red), la **segunda** (`.1`, gateway por
defecto de la subred) y la **última** (`.255` en un /24, broadcast). Las IPs **usables** van de `.2` a
`.254` = **253 hosts** por subred /24.

> Este detalle **varía según el proveedor**: AWS reserva las primeras **cuatro** (`.0`–`.3`) más la
> última, por lo que ahí los hosts arrancan en `.4`. En **OCI** arrancan en `.2`.

**Subred pública vs. privada: Internet Gateway y NAT Gateway**

Lo que vuelve a una subred "pública" o "privada" no es una propiedad mágica, sino **si su tabla de
rutas tiene o no un camino hacia internet**, y a través de qué gateway.

- **Internet Gateway (IGW)** — puerta de **doble vía**. La subred pública enruta el tráfico de internet
  (`0.0.0.0/0`) hacia el IGW, lo que permite tanto **recibir** conexiones desde internet (un usuario
  abre la web) como **salir** a internet. La VM usa este gateway.
- **La subred privada NO enruta al IGW**, por lo que la base de datos queda **inaccesible desde
  internet** (seguridad por diseño): lo que no tiene puerta a la calle no se puede tocar desde la calle.
- **Comunicación interna**: dentro de una misma VCN, todas las subredes se comunican entre sí por la red
  interna **sin necesidad de gateways**. Por eso la VM (pública) puede hablarle a la base de datos
  (privada), mientras que internet no puede. Este es el flujo central del proyecto:
  `internet → VM → (red privada) → base de datos`.

**¿Qué es NAT (Network Address Translation)?**

NAT significa *Network Address Translation* (traducción de direcciones de red). Es una técnica que
**traduce** las IP privadas (no enrutables en internet, ej. `10.0.2.x`) a una IP pública compartida.

El **NAT Gateway** permite que la subred privada **salga** a internet (ej. descargar actualizaciones)
pero **bloquea** cualquier conexión entrante:
- Cuando un recurso privado inicia una conexión hacia afuera, el NAT reemplaza la IP de origen privada
  por su propia IP pública, envía la petición y, al volver la respuesta, la traduce de regreso a la IP
  privada que corresponde.
- Como la conexión **siempre se inicia desde adentro**, y desde afuera solo se ve la IP del NAT (nunca
  las IP privadas), nadie de internet puede iniciar una conexión hacia los recursos privados.

Es el mismo mecanismo que usa el router de una casa: todos los dispositivos comparten una sola IP
pública para navegar, pero nadie de internet puede conectarse directamente a ellos.

| | Internet Gateway | NAT Gateway |
|---|---|---|
| Entrada desde internet | Sí | No |
| Salida a internet | Sí | Sí |
| Lo usa la subred… | Pública (VM) | Privada (base de datos) |

**Recursos definidos en `network.tf`** (se completan a medida que se construyen)

**1. VCN (`oci_core_vcn.vcn`)** — la red virtual base, con CIDR `10.0.0.0/16`. Argumentos:
`compartment_id`, `cidr_blocks`, `display_name`, `dns_label`. Es el contenedor donde viven las subredes
y los gateways.

**2. Internet Gateway (`oci_core_internet_gateway.igw`)** — puerta de doble vía para la subred pública;
permite que la VM reciba tráfico de internet y salga a él. Se asocia a la VCN con
`vcn_id = oci_core_vcn.vcn.id`.

> Nota sobre `.id`: ese `id` es un **atributo exportado** por la VCN, no un argumento que se escribe; OCI
> lo genera al crear la red (antes de eso, en `terraform plan` aparece como "known after apply"). Por eso
> Terraform crea primero la VCN y luego el gateway que la referencia.

**3. NAT Gateway (`oci_core_nat_gateway.nat`)** — puerta de una sola vía (solo salida) para la subred
privada; permite que los recursos privados salgan a internet (ej. actualizaciones) sin aceptar
conexiones entrantes. Se asocia a la VCN con `vcn_id`.

**4. Route table pública (`oci_core_route_table.public_rt`)** — define el camino de salida de la subred
pública. Contiene una regla (`route_rules`) que envía el tráfico de internet al Internet Gateway.

**5. Route table privada (`oci_core_route_table.private_rt`)** — igual que la anterior, pero envía el
tráfico de internet al NAT Gateway (salida sin entrada) para la subred privada.

**Sobre las reglas de ruteo (`route_rules`)** — cada regla indica a qué destino aplica y por qué puerta
sale:
- `destination`: rango de IP de destino al que aplica la regla, en formato CIDR. `0.0.0.0/0` es la
  **ruta por defecto** (catch-all): abarca todas las direcciones posibles.
- `network_entity_id`: el gateway por el que se envía ese tráfico (IGW o NAT).
- El tráfico **interno** de la VCN (`10.0.0.0/16`) no necesita regla: OCI lo enruta automáticamente con
  una ruta local implícita y, como el ruteo usa la coincidencia más específica (*longest prefix match*),
  el tráfico local nunca pasa por `0.0.0.0/0`. En la práctica, `0.0.0.0/0` captura solo lo que va a
  internet.

**La VCN es privada y aislada por defecto (*secure by default*)** — al crearse, una VCN usa
direccionamiento **privado** (RFC 1918, ej. `10.0.0.0/16`) y **no tiene ninguna conexión a internet**:
queda aislada hasta que se le agregan gateways y rutas. Lo "público" no viene de fábrica, se construye
explícitamente a nivel de subred (ruta a un Internet Gateway + IP pública en la instancia). Una IP
pública siempre está mapeada sobre la IP privada que la instancia tiene dentro de la VCN.

**6. Subred pública (`oci_core_subnet.pblc_subnet`)** — subred `10.0.1.0/24` con `route_table_id`
apuntando a `public_rt`, `prohibit_public_ip_on_vnic = false` (permite IPs públicas) y `security_list_ids`
apuntando a la Security List pública. Es donde vivirá la VM.

**Security Lists — el firewall de la subred**

Una *security list* controla qué tráfico se permite hacia/desde una subred. Es **stateful**: si se
permite una conexión de entrada, la respuesta sale automáticamente. Se diferencia de la route table —
la route table define **por dónde** va el tráfico, la security list define **si se permite**. Tiene
reglas en dos direcciones: `ingress_security_rules` (entrada) y `egress_security_rules` (salida); cada
regla lleva protocolo (`6` = TCP), origen/destino (CIDR) y puerto (`tcp_options { min, max }`).

**7. Security List pública (`oci_core_security_list.public_sl`)** — firewall de la subred pública.
Ingress: puertos 22 (SSH), 80 (HTTP) y 5000 (Flask) desde `0.0.0.0/0`. Egress: todo permitido. Se asocia
a la subred pública mediante `security_list_ids`.

**Puertos vs. protocolos (y qué es TCP)**

Son dos capas distintas que suelen confundirse:
- **Servicio** (qué aplicación): SSH, HTTP, Flask, MySQL… se identifican por su **puerto** (22, 80,
  5000, 3306).
- **Protocolo** (cómo viaja la información): TCP, UDP, ICMP. Un servicio **usa** un protocolo para viajar.

Analogía: la **IP** es el edificio, el **puerto** es el apartamento (qué servicio) y el **protocolo** es
el idioma con que se conversa.

| Servicio | Puerto | Protocolo |
|---|---|---|
| SSH | 22 | TCP |
| HTTP | 80 | TCP |
| Flask | 5000 | TCP |
| MySQL | 3306 | TCP |
| DNS | 53 | UDP |
| ping | — | ICMP (sin puerto) |

**¿Qué es TCP? (en detalle)**

TCP = *Transmission Control Protocol* (Protocolo de Control de Transmisión). El nombre lo resume:
*Transmission* (envío de datos) + *Control* (gestiona y verifica la conexión) + *Protocol* (conjunto de
reglas acordadas para comunicarse).

Es un protocolo **orientado a conexión**: antes de enviar un solo byte, las dos máquinas se "saludan"
para abrir la conexión, con el *three-way handshake* (saludo de 3 pasos):

```text
Cliente  ──── SYN ────►  Servidor     "¿me escuchás?"
Cliente  ◄── SYN-ACK ──  Servidor     "sí, ¿y vos a mí?"
Cliente  ──── ACK ────►  Servidor     "sí, dale, hablemos"
```

Recién después de ese saludo fluyen los datos. TCP ofrece **3 garantías**:

| Garantía | Qué significa |
|---|---|
| **Entrega** | Cada paquete se confirma (ACK); si uno se pierde, se reenvía |
| **Orden** | Si los paquetes llegan desordenados, TCP los reordena |
| **Integridad** | Detecta paquetes corruptos y los vuelve a pedir |

Es como una **carta certificada con acuse de recibo**: sabés que llegó, completa y en orden. Esa
fiabilidad cuesta algo de latencia y overhead (por el handshake y las confirmaciones); por eso, donde la
velocidad importa más que la perfección (video en vivo, juegos), se usa UDP, que se saltea todo eso.

En este proyecto **todo va sobre TCP** (SSH, HTTP, Flask, MySQL) porque ninguno tolera datos perdidos,
desordenados o corruptos: una web a la que le faltan bytes se rompe, un comando SSH alterado es peligroso
y un `INSERT` a medias corrompe la base de datos.

**8. Security List privada (`oci_core_security_list.private_sl`)** — firewall de la subred privada.
Egress: todo permitido. Ingress: **una sola regla**, puerto 3306 (MySQL) con `source = "10.0.1.0/24"`
(solo la subred pública). Esta regla es el núcleo de la seguridad del proyecto: la base de datos solo
acepta conexiones desde la VM, de nadie más.

**9. Subred privada (`oci_core_subnet.prvt_subnet`)** — subred `10.0.2.0/24` con `route_table_id`
apuntando a `private_rt`, `security_list_ids` a la `private_sl` y `prohibit_public_ip_on_vnic = true`
(sin IP pública). Es donde vivirá la base de datos MySQL.

Con esto la red queda completa: **1 VCN, 1 Internet Gateway, 1 NAT Gateway, 2 route tables, 2 subredes y
2 security lists**.

**Firewall stateful (cómo vuelve la respuesta)**

Las security lists de OCI son *stateful* por defecto: el firewall **recuerda las conexiones** que se
establecen. Cuando se permite una conexión de **entrada**, la **respuesta de salida se autoriza sola** —
no hace falta una regla aparte para el regreso. Lo opuesto sería un firewall *stateless*, que trata cada
paquete de forma independiente y obliga a escribir reglas para **ambas** direcciones.

Ejemplo en el proyecto: cuando la VM se conecta a la base de datos por el puerto 3306, la respuesta de la
base de datos vuelve a la VM **automáticamente**, porque el firewall recuerda que esa conversación ya
estaba autorizada. Por eso alcanza con definir las reglas en el sentido en que se **inicia** la conexión.

**¿Para qué sirve la regla de `egress` si el firewall es stateful?**

Existen dos tipos de tráfico saliente, y son distintos:
- **Respuestas** a conexiones que alguien inició *hacia* el recurso → las maneja el **stateful** (automático).
- **Conexiones nuevas que el recurso inicia él mismo** hacia afuera → las gobierna la **regla de `egress`**.

El stateful solo cubre el regreso de conversaciones que empezaron afuera. Si el recurso quiere **arrancar**
una conexión por su cuenta —por ejemplo, la base de datos bajando una actualización por el NAT, o la VM
iniciando la conexión al puerto 3306 de la base de datos— eso lo permite el `egress`. Sin esa regla, un
recurso podría responder a las visitas (stateful) pero no podría iniciar tráfico propio. En resumen:
**stateful = respuestas automáticas; `egress` = lo que el recurso decide iniciar por su cuenta.**

**El flujo de tráfico (analogía de los mensajeros)**

La VM es como un **depósito con dos puertas**: una pública (da a internet) y una privada (da a la red
interna de la VCN). El recorrido de una petición es:
1. Un usuario entra por la **puerta pública** (IP pública de la VM) desde internet.
2. Cuando la VM necesita datos de la base de datos, sale por su **puerta privada** (IP privada de la VM)
   y viaja por la **red interna**.
3. El firewall de la subred privada ve que la conexión viene del rango permitido (`10.0.1.0/24`) y la
   deja pasar.
4. Entrega a la **base de datos** (IP privada `10.0.2.x`), que nunca tuvo contacto con internet.

La respuesta vuelve por el mismo camino, autorizada sola por tratarse de un firewall *stateful*.

- **UDP** (*User Datagram Protocol*): rápido pero sin garantías ni confirmación; ideal para streaming,
  juegos o DNS, donde importa más la velocidad que la perfección.
- **ICMP** (*Internet Control Message Protocol*): no transporta datos de aplicación, sirve para
  diagnóstico (lo usa `ping`) y **no usa puertos**.

En este proyecto, SSH/HTTP/Flask/MySQL son **todos TCP** (`protocol = "6"`), variando solo el puerto; por
eso el bloque de configuración se llama `tcp_options`.

---

### 5.5 Definición de la VM (`compute.tf`)

`compute.tf` tiene tres partes: dos *data sources* (consultas a OCI) y el recurso de la instancia.

**Data sources (consultar vs. crear)**

Un *data source* (`data "..." "..." {}`) **lee/consulta** información que ya existe en OCI, a diferencia
de un `resource` que la **crea**. Se referencia con el prefijo `data.`.

- **`oci_identity_availability_domains.ads`**: consulta los *availability domains* (datacenters físicos
  dentro de la región). Se consulta a nivel **tenancy** porque los AD pertenecen a la cuenta, no a un
  compartment. Devuelve una lista; se usa el primero con
  `data.oci_identity_availability_domains.ads.availability_domains[0].name`.
- **`oci_core_images.ubuntu`**: busca en el catálogo de OCI la imagen más reciente de Ubuntu 22.04
  compatible con el shape (`sort_by = TIMECREATED`, `sort_order = DESC`). Se filtra por `shape` para
  garantizar compatibilidad de arquitectura (x86 vs ARM). Se usa `images[0].id` (la más nueva). Se
  consulta en vez de hardcodear un OCID porque las imágenes cambian por región y se actualizan seguido.

**Instancia (`oci_core_instance.vm`)**

La VM en sí. Campos principales: `compartment_id`, `availability_domain` (del data source), `shape`
(`var.vm_shape`) y `display_name`. Más bloques/mapas:
- `shape_config` (bloque): como el shape es **Flex**, declara los recursos: `ocpus = 1`, `memory_in_gbs = 8`.
- `source_details` (bloque): de qué imagen arranca (`source_id = data.oci_core_images.ubuntu.images[0].id`).
- `create_vnic_details` (bloque): la tarjeta de red (ver "VNIC").
- `metadata` (mapa, lleva `=`): información que recibe la VM al arrancar; aquí va `ssh_authorized_keys`.

**¿Qué es una VNIC?**

VNIC = *Virtual Network Interface Card* (tarjeta de red virtual). Es el "adaptador de red" de la VM: la
conecta a una subred y es donde viven sus IPs. `create_vnic_details` la configura con `subnet_id` (a qué
subred se enchufa) y `assign_public_ip` (si se le asigna IP pública).

**IP privada vs. pública**

- La **IP privada** se asigna **siempre y automáticamente**, del rango de la subred (`10.0.1.x`); no se pide.
- La **IP pública** es **opcional**: se asigna solo si se pide explícitamente con `assign_public_ip = true`
  y siempre que la subred lo permita (`prohibit_public_ip_on_vnic = false`). OCI la toma de su pool y el
  valor real se conoce tras el `apply` (`known after apply`).

**Inyección de la llave SSH**

`metadata = { ssh_authorized_keys = join("\n", local.ssh_public_keys) }` coloca las llaves **públicas**
dentro de la VM al arrancar (en `~/.ssh/authorized_keys` del usuario por defecto). La llave **privada**
(`~/.ssh/johel`) queda **local** en la máquina del usuario, protegida por permisos de archivo, y
nunca se sube a OCI ni al repositorio. Al conectarse por SSH, la VM verifica que la privada del cliente
haga pareja con una pública autorizada.

**En un equipo de varias personas**

El campo `ssh_authorized_keys` admite **varias llaves públicas** (una por línea). Para dar acceso a, por
ejemplo, 10 personas: cada integrante genera su propio par y comparte solo su llave **pública** (que no es
secreta); todas esas públicas se juntan en la **misma** configuración que se despliega, y cada quien
conserva su **privada** local. La lista de llaves autorizadas termina viviendo en `~/.ssh/authorized_keys`
**de la VM**. En este proyecto las llaves públicas se mantienen en el archivo **`ssh_keys.tf`** (que sí se
sube a git, porque las públicas no son secretas): cada integrante agrega la suya a la lista por PR, y
`compute.tf` las une con `join("\n", local.ssh_public_keys)`. La de Johel se llama `johel`.

> Nota: el `user_data` (script de instalación de la app) se agregará a la instancia más adelante, cuando
> exista la base de datos, porque necesita su IP privada.

---

### 5.6 Definición de la base de datos (`database.tf`)

Se usa el servicio administrado **OCI MySQL DB System** (`oci_mysql_mysql_db_system`): Oracle gestiona el
motor, los parches y los backups; el equipo solo lo usa.

| Campo | Función |
|---|---|
| `compartment_id` | Compartment donde se crea |
| `availability_domain` | Datacenter; reusa el mismo data source que la VM |
| `subnet_id = oci_core_subnet.prvt_subnet.id` | La coloca en la subred **privada** → sin IP pública, inalcanzable desde internet |
| `shape_name` | Tamaño del MySQL (`MySQL.2`) |
| `data_storage_size_in_gb = 50` | Almacenamiento (50 GB es el mínimo) |
| `admin_username` / `admin_password` | Credenciales del admin (variables) |
| `is_highly_available` | Alta disponibilidad (ver abajo) |

**Alta disponibilidad (`is_highly_available`)**

- `true`: OCI crea **3 instancias** (1 primaria + 2 secundarias) en distintos fault domains, con failover
  automático y sin pérdida de datos si una falla. Cuesta ~3x.
- `false` (elegido): **1 sola instancia**, más simple y barata; si falla, la DB se cae hasta recuperarse.

Se eligió `false` por ser un **lab** (no producción): no se necesita la resiliencia de 3 nodos para guardar
nombres en un formulario. En producción crítica iría `true`. Detalle importante: HA protege la
**disponibilidad** (uptime), **no** reemplaza los **backups** (que protegen de borrados/corrupción); OCI
MySQL hace backups automáticos por defecto.

**Requisitos a tener en cuenta:**
- La `admin_password` debe cumplir la política de OCI MySQL: **mayúscula + minúscula + número + símbolo**
  (8-32 caracteres).
- El DB System tarda **~10-20 min** en quedar `ACTIVE` al aplicar.

---

### 5.7 Aplicación web Flask y aprovisionamiento (`app/` + `userdata.tpl`)

**La aplicación (`app/`)**

Es una app web en Python con **Flask**, en tres archivos:
- `app/app.py`: el backend. Sirve el formulario (GET `/`), recibe el nombre (POST) y lo inserta en MySQL
  con una consulta parametrizada (`%s`, evita inyección SQL). Al arrancar ejecuta `init_db()`, que crea la
  base `nombresdb` y la tabla `nombres(id, nombre)` si no existen. Lee la conexión a la DB desde variables
  de entorno (`DB_HOST`, `DB_USER`, `DB_PASSWORD`, `DB_NAME`).
- `app/templates/index.html`: el formulario (campo de texto + botón) y el mensaje de confirmación.
- `app/requirements.txt`: dependencias (`flask`, `mysql-connector-python`).

**El aprovisionamiento (`userdata.tpl`)**

`user_data` es un **script que la VM ejecuta sola en su primer arranque** (lo corre *cloud-init*); evita
instalar todo a mano por SSH. El `userdata.tpl` hace, en orden: (1) instala paquetes del sistema
(`python3-pip`, `mysql-client`, `netcat`), (2) escribe los archivos de la app en la VM (con *heredocs*),
(3) instala las dependencias de Python, (4) crea un servicio **systemd**, y (5) lo activa y arranca.

Conceptos usados:
- **Heredoc** (`cat > archivo <<'FIN' ... FIN`): escribe en un archivo todo el texto entre los dos
  marcadores. El marcador (`PYEOF`, `HTMLEOF`, etc.) es un nombre elegido libremente; solo deben coincidir
  apertura y cierre. Las comillas (`<<'FIN'`) evitan que bash expanda los `$` del contenido.
- **systemd**: el administrador de servicios de Linux. El archivo `.service` indica cómo correr la app
  (`ExecStart`), con qué variables de entorno (`Environment=`, que conectan con el `os.environ[...]` de
  `app.py`) y que la reinicie si se cae (`Restart=always`). Así arranca al bootear y sobrevive caídas.
- Detalles que importan: el `#!/bin/bash` debe ser la **primera línea** (si no, cloud-init no lo reconoce)
  y en un `.service` los comentarios van en su **propia línea** (no al final de un valor).

**La integración con Terraform (`compute.tf`)**

`userdata.tpl` es un **template**: tiene huecos `${...}` que Terraform rellena con `templatefile(...)`:
- `db_host = oci_mysql_mysql_db_system.db.endpoints[0].ip_address` → IP privada de la DB.
- `db_user` / `db_password` / `db_name` → credenciales de la DB.
- `app_py` / `index_html` / `requirements` → el **contenido** de los archivos de `app/`, leído con
  `file()` para no duplicar el código.

El resultado se codifica con `base64encode(...)` (OCI lo exige). Y como el `user_data` referencia la IP
de la DB, Terraform crea **primero la base de datos** y **después la VM** (dependencia automática): cuando
la VM arranca, la DB ya existe y la app puede conectarse.

**Flujo completo**

```text
terraform apply
  → crea la DB (espera a que esté ACTIVE)
  → crea la VM → cloud-init corre userdata.tpl: instala + escribe la app + systemd levanta Flask
Flask se conecta a la DB por su IP privada (red interna, puerto 3306)
Usuario → http://<vm_public_ip> → formulario → INSERT en la tabla nombres
```

---

### 5.8 Despliegue (init / validate / plan / apply)

El despliegue se hace desde la carpeta `lab-vm-db-oci/` (donde viven los `.tf`) con la secuencia estándar:

```bash
terraform init      # descarga el provider de OCI (una sola vez)
terraform validate  # revisa la sintaxis (offline)
terraform plan      # muestra los recursos a crear, sin crear nada
terraform apply     # crea la infraestructura (se confirma con "yes")
```

El `apply` crea los 11 recursos (red + VM + DB) y tarda ~10-20 min, principalmente por el MySQL DB System.

**Problemas reales encontrados y cómo se resolvieron** (parte del aprendizaje):

1. **"No configuration files":** se corrió `terraform` desde la carpeta equivocada. Solución: ejecutarlo
   siempre desde `lab-vm-db-oci/` (donde están los `.tf`); `git`, en cambio, va desde la raíz del repo.
2. **`401-NotAuthenticated`** en los data sources: un OCID tenía un error de transcripción (una `I`
   mayúscula, cuando los OCID son todo minúsculas). Solución: re-copiar `tenancy_ocid`, `user_ocid` y
   `fingerprint` con copy-paste desde el "Configuration file" de la consola, no a mano.
3. **Shape End of Life:** el shape `MySQL.VM.Standard.E3.1.8GB` estaba descontinuado; OCI ahora usa shapes
   **ECPU**. Solución: cambiar `shape_name` a `MySQL.2`. (El provider estaba 105 versiones atrás, lo que
   explica que referenciara shapes viejos.)
4. **El `user_data` fallaba por el lock de apt:** al bootear, Ubuntu corre procesos de apt automáticos
   que toman el lock; nuestro `apt-get` chocaba con eso y, por el `set -e`, abortaba todo el script (no se
   instalaba la app). Solución: un bucle `retry` que reintenta `apt-get` hasta que el lock se libere.
5. **La web daba "connection refused" aunque la app corría:** OCI tiene **dos** capas de firewall y solo
   habíamos abierto una (ver detalle abajo).

> 📸 Captura pendiente: salida del `plan` (`11 to add`) y del `Apply complete!`.

**Las dos capas de firewall en OCI (por qué la web daba "connection refused")**

Para que un puerto sea accesible desde internet en OCI hay que abrirlo en **dos** lugares:

1. **Security list** (firewall a nivel de **red**/VCN): controla el tráfico que entra a la subred. Acá ya
   teníamos el 80 abierto (en `public_sl`).
2. **Firewall del sistema operativo** (`iptables`, **dentro** de la VM): las imágenes de OCI (Ubuntu /
   Oracle Linux) vienen con reglas que **bloquean todos los puertos entrantes menos el 22 (SSH)** por defecto.

La app Flask corría y escuchaba en el puerto 80, y la security list dejaba pasar el 80 — pero el
`iptables` de la VM lo **seguía rechazando**, por eso el navegador daba *"connection refused"*: el paquete
pasaba la primera capa (red) y moría en la segunda (SO).

**Solución** (agregada al `userdata.tpl`):
```bash
iptables -I INPUT -p tcp --dport 80 -j ACCEPT
netfilter-persistent save
```

**Lección:** en OCI, abrir un puerto requiere las **dos** capas — la security list (red) **y** el firewall
del SO (iptables). Abrir solo una no alcanza.

### 5.9 Validación funcional y evidencias

Desplegado todo, se obtienen las IPs con `terraform output` y se valida:

- **Web funcionando:** abrir `http://<vm_public_ip>` → se ve el formulario (título, campo, botón).
- **Inserción:** ingresar un nombre y enviar → aparece el mensaje de confirmación.
- **Conectividad privada VM↔DB:** por SSH a la VM (`ssh -i ~/.ssh/johel ubuntu@<vm_public_ip>`):
  - `nc -zv <db_private_ip> 3306` → conexión exitosa
  - `mysql -h <db_private_ip> -u admin -p` → `USE nombresdb; SELECT * FROM nombres;` → se ve el nombre
- **DB no pública:** confirmar que el MySQL DB System no tiene IP pública (solo responde en la red interna).

**Evidencias a entregar (capturas):**
- [ ] Arquitectura desplegada en la consola de OCI
- [ ] VM con IP pública
- [ ] Base de datos en subred privada (sin IP pública)
- [ ] Página web en funcionamiento
- [ ] Formulario antes del envío
- [ ] Mensaje de confirmación después del envío
- [ ] Nombre almacenado en la base de datos (`SELECT * FROM nombres;`)
- [ ] Conectividad privada VM↔DB (`nc` / `mysql`)

### 5.10 Limpieza de recursos

Al terminar (y **después** de capturar las evidencias), se destruye todo para no consumir créditos:

```bash
terraform destroy   # se confirma con "yes"
```

Conviene verificar en la consola de OCI que los recursos —sobre todo el MySQL DB System, que es el que
más consume— quedaron eliminados.
