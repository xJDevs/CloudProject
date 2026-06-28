# Outputs: valores que TF muestra al terminar el apply, necesario para no tener que ir a buscarlos en la consola

# las IPs las asigna OCI de forma automatica

output "vm_public_ip" {
    value = oci_core_instance.vm.public_ip
}

output "vm_private_ip" {
    value = oci_core_instance.vm.private_ip
}

output "db_private_ip" {
    value = oci_mysql_mysql_db_system.db.endpoints[0].ip_address
}