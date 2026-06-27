# Proyecto Cloud — Guía para el equipo (Cómo continuar)

Este repositorio contiene el Trabajo Final del curso Cloud: una **VM con app web Flask + base de datos
MySQL privada en OCI**, desplegada con **Terraform**.

Esta guía es el **punto de entrada** para cualquier integrante que retome el proyecto.

## Estructura del repositorio

```
Proyecto/
├── README.md              ← esta guía (cómo continuar)
├── Cloud_Project_Plan.md  ← checklist de avance (qué está hecho y qué falta)
├── reporte_escrito.md     ← reporte / bitácora (qué es cada cosa y por qué)
└── lab-vm-db-oci/         ← código Terraform
    ├── provider.tf
    ├── variables.tf
    ├── terraform.tfvars   ← PRIVADO, no se sube (credenciales)
    └── ... (network.tf, compute.tf, database.tf, userdata.tpl, outputs.tf, app/)
```

## ¿Cómo sé en qué punto va el proyecto?

1. Abrí **`Cloud_Project_Plan.md`**: el primer cuadro `[ ]` sin marcar es el siguiente paso a hacer.
2. Leé **`reporte_escrito.md`** para entender el porqué de cada decisión y cada comando usado.

## Cómo se prepara cada integrante

Cada integrante que vaya a ejecutar Terraform arma su propio `terraform.tfvars`. Hay una **plantilla**
lista en `lab-vm-db-oci/terraform.tfvars.example` (esa sí está en git):

1. Copiar la plantilla: `cp terraform.tfvars.example terraform.tfvars`
2. Crear una **API key propia** en la consola de OCI (perfil → API keys → Add API key → Generate) y poner
   **tus** valores: `user_ocid`, `fingerprint`, `private_key_path`.
3. Completar los valores **compartidos** (iguales para todo el equipo): `tenancy_ocid`, `compartment_ocid`,
   `region`.
4. La `db_admin_password` se comparte por un **canal seguro** (gestor de contraseñas / vault), nunca por git.
5. Agregar tu **llave pública SSH** a `lab-vm-db-oci/ssh_keys.tf` (una línea en la lista), por PR. Las
   públicas no son secretas, así que ese archivo **sí** se sube a git.

| Qué | Dónde va | Detalle |
|---|---|---|
| **Personales** (`user_ocid`, `fingerprint`, `private_key_path`) | tu `terraform.tfvars` (local) | Cada quien crea su API key |
| **Compartidas no-secretas** (`tenancy_ocid`, `compartment_ocid`, `region`) | tu `terraform.tfvars` | Identificadores; por el canal del equipo |
| **Compartida secreta** (`db_admin_password`) | tu `terraform.tfvars` | Por gestor de contraseñas / vault |
| **Llaves públicas SSH** | `ssh_keys.tf` (en git) | Cada uno agrega la suya por PR |

> El `terraform.tfvars` real y la llave `.pem` **nunca** se suben al repo (ver `.gitignore`); la plantilla
> `terraform.tfvars.example` y `ssh_keys.tf` (solo públicas) **sí** se suben.

## ⚠️ El `apply` y el `destroy` los hace SOLO Johel

**Regla del equipo:** únicamente **Johel** ejecuta `terraform apply` y `terraform destroy`. El resto del
equipo colabora escribiendo y revisando el código `.tf`, pero **no** despliega.

**¿Por qué?**

- **El estado (`terraform.tfstate`):** al hacer `apply`, Terraform genera un archivo de estado que
  "recuerda" qué recursos existen en la nube. Ese estado vive en la máquina de quien corrió el `apply`.
  Si varias personas hacen `apply` por separado, cada una tendría un estado distinto y se crearían
  **recursos duplicados** o se **pisarían** entre sí, dejando la infraestructura inconsistente.
- **Una sola fuente de verdad:** con un único responsable del despliegue, el estado siempre refleja lo
  que realmente está creado en OCI.
- **Control de créditos:** evita levantar recursos duplicados que consuman los $300 de créditos sin
  querer (el MySQL DB System tiene costo por hora).
- **Limpieza segura:** al final, Johel corre un único `terraform destroy` y se asegura de que no quede
  nada encendido gastando créditos.

En resumen: **un solo "deployer" = un solo estado = cero conflictos**.

## Flujo de trabajo sugerido

1. El equipo escribe/edita el código `.tf`.
2. Johel revisa, integra y ejecuta:
   ```bash
   terraform init      # descarga el provider (solo la primera vez)
   terraform validate  # revisa que la sintaxis esté bien
   terraform plan      # muestra qué se va a crear, sin crear nada
   terraform apply     # crea la infraestructura en OCI
   ```
3. Para probar, se usa la IP pública que devuelve `terraform output`.
4. Al terminar, Johel ejecuta `terraform destroy`.

## Qué NO se sube al repositorio

Definido en `.gitignore`:
- `terraform.tfvars` → credenciales
- `*.pem` → llaves privadas
- `*.tfstate*` → estado del despliegue
- `.terraform/` → cache de plugins que descarga Terraform
