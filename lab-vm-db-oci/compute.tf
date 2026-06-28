# data: realiza una consulta, no crea nada 

# data source: consulta los availability domains de la tenancy
data "oci_identity_availability_domains" "ads" {
  compartment_id = var.tenancy_ocid

  # se usa el tenancy y no compartment porque los ADs pertenecen a la cuenta, no a un compartimiento puntual 
}

# Data consulta por catologo de imagenes de Ubuntu 
data "oci_core_images" "ubuntu" {
  compartment_id           = var.compartment_ocid
  operating_system         = "Canonical Ubuntu" # nombre oficial en OCI
  operating_system_version = "22.04" # version de Ubuntu
  shape                    = var.vm_shape # se le pasa de variable el shape y Terraform se encarga de traer una imagen compatible
  sort_by                  = "TIMECREATED" # ordena por fecha de creacion
  sort_order               = "DESC" # mas nueva primero, dejandola en la posicion [0] del array que devuelve el data source
}


# Creamos la instancia 

resource "oci_core_instance" "vm" {
  compartment_id = var.compartment_ocid
  availability_domain = data.oci_identity_availability_domains.ads.availability_domains[0].name # se toma el primero del array
  display_name = "web_vm"
  shape = var.vm_shape 

  # imagen que va a usar la instancia
  source_details { 
    source_type = "image"
    source_id = data.oci_core_images.ubuntu.images[0].id
  }

  # recursos de la VM 
  shape_config {
      ocpus = 1
      memory_in_gbs = 8
    }

  # VNIC: Virtual Network Interface Card. Es la tarjeta de red de la VM 
  create_vnic_details {
    subnet_id = oci_core_subnet.pblc_subnet.id # conectamos la subnet publica 
    assign_public_ip = true # asignamos ip publica 
  }
 
  # metadata: información que se le entrega a la vm al momento de nacer
  metadata = {
    ssh_authorized_keys = join("\n", local.ssh_public_keys) # las llaves que dan acceso por SSH

    # user_data: script que corre al arrancar la VM (instala y levanta la app)
    # templatefile inyecta la IP privada de la DB y el contenido de los archivos de app/
    user_data = base64encode(templatefile("${path.module}/userdata.tpl", {
      db_host      = oci_mysql_mysql_db_system.db.endpoints[0].ip_address
      db_user      = var.db_admin_username
      db_password  = var.db_admin_password
      db_name      = "nombresdb"
      app_py       = file("${path.module}/app/app.py")
      index_html   = file("${path.module}/app/templates/index.html")
      requirements = file("${path.module}/app/requirements.txt")
    }))
  }

}