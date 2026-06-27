# credenciales del provider de oci, se rellenan en terraform.tfvars, aca solo se declaran los tipos 

variable "tenancy_ocid"     { type = string }
variable "user_ocid"        { type = string }
variable "fingerprint"      { type = string }
variable "private_key_path" { type = string }
variable "region"           { type = string }

# compartment donde van a vivir todos los recursos que se creen con terraform

variable "compartment_ocid" { type = string }

# las llaves publicas SSH ya no son variable: viven en ssh_keys.tf (ese si se sube a git)

# Tamaño de la vm. Se podria usar una micro que es free, pero para efectos de aprendizaje, se usara una flex, ya que para esta se necesita declarar de manera explicita la cantidad de OCPU y RAM

variable "vm_shape" {
  type    = string
  default = "VM.Standard.E5.Flex"
}

# usuario admin de la base de datos

variable "db_admin_username" {
  type    = string
  default = "admin"
}

# clave del admin de la bd, sensitive evita que aparezca en los logs
variable "db_admin_password" {
  type      = string
  sensitive = true
}