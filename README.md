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

Cada integrante tiene su **propia cuenta de OCI** ($300 c/u), así que **cada uno despliega su propia
copia** del proyecto. Lo único compartido es el **código** (git); el `terraform.tfvars` es **personal**,
con los valores de tu propia cuenta.

1. Clonar el repo (el código compartido).
2. Crear una **API key propia** en **tu** cuenta de OCI (perfil → API keys → Add API key → Generate).
3. Copiar la plantilla y rellenarla con los valores de **tu** cuenta:
   `cp terraform.tfvars.example terraform.tfvars` → `user_ocid`, `fingerprint`, `private_key_path`,
   `tenancy_ocid`, `compartment_ocid`, `region`, `db_admin_password` (todos tuyos).
4. Agregar tu **llave pública SSH** a `lab-vm-db-oci/ssh_keys.tf` por PR (las públicas no son secretas).
5. Desplegar tu propia copia.

| Qué | Dónde | Detalle |
|---|---|---|
| **Código** (`.tf`, `ssh_keys.tf`) | git (compartido) | Todos usan el mismo |
| **Todo el `terraform.tfvars`** | local, personal | Valores de **tu propia cuenta** OCI (tenancy, region, creds, db_password) |
| **Tu llave pública SSH** | `ssh_keys.tf` (en git) | Las públicas no son secretas |

> El `terraform.tfvars` real y la llave `.pem` **nunca** se suben (ver `.gitignore`). Como cada uno tiene
> su cuenta, los deployments son **independientes**: no se pisan entre sí ni hace falta un estado remoto
> compartido.

## El despliegue "oficial" lo hace Johel

**Regla del equipo:** como la entrega es **una sola y compartida** (los 3 entregan lo mismo), el
despliegue **oficial** —el que genera las capturas y evidencias del reporte— lo hace **Johel**. El resto
colabora escribiendo y revisando el código `.tf`.

Como cada quien tiene su **propia cuenta** de OCI, los deployments son **independientes** (no se pisan).
Por eso cualquiera **puede** desplegar su propia copia para practicar o verificar; pero la evidencia que
se entrega sale de **un solo despliegue**, para que sea consistente.

**¿Por qué un solo despliegue oficial?**

- **Entrega consistente:** una sola corrida = un set de capturas/IPs/evidencias coherente en el reporte
  (evita mezclar 3 demos distintos).
- **Control de créditos:** cada uno cuida sus propios $300; si alguien despliega su copia de prueba, es su
  responsabilidad **destruirla** al terminar (el MySQL DB System tiene costo por hora).
- **Sin conflictos:** al ser cuentas separadas, nadie pisa el estado de otro (cada uno tiene el suyo).

En resumen: **mismo código para todos; un despliegue oficial para la evidencia; cada uno libre de probar el suyo.**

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
