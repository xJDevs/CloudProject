# MySQL DB System administrado por OCI, vive en la subred PRIVADA (sin IP publica)

resource "oci_mysql_mysql_db_system" "db" {
  compartment_id      = var.compartment_ocid
  availability_domain = data.oci_identity_availability_domains.ads.availability_domains[0].name
  subnet_id           = oci_core_subnet.prvt_subnet.id # subred privada, asi no queda expuesta a internet

  # shape del servicio (ECPU): los viejos VM.Standard.* estan End of Life, ahora se usan shapes ECPU (MySQL.2, MySQL.4...)
  shape_name              = "MySQL.2"
  data_storage_size_in_gb = 50 # 50 GB es el minimo permitido

  # usuario y clave del admin de la base de datos
  admin_username = var.db_admin_username
  admin_password = var.db_admin_password

  display_name        = "mysql_db"
  is_highly_available = false # esto nos da redundancia, como es un lab, va en false, solo se necesita una BD. Si fuese un sistema en produccion critico, deberia ser true. El true habilita 3 BDs en diferentes ADs, permitiendo alta disponibilidad (+ costo). No reemplaza backups, aunque OCI hace backups automaticos  
}
