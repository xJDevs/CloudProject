# recursos de red que terraform creara en OCI

# VCN: red que nace privada en la nube. Se expoone a internet de manera intencional por medio de una public subnet. Este tipo de aislamiento se le conoce como "secure by default"

resource "oci_core_vcn" "vcn" {

    compartment_id = var.compartment_ocid
    cidr_blocks = ["10.0.0.0/16"] # rangos de ip que tendrá la red
    display_name = "private_vcn"
    dns_label = "privatevcn" 

    # dns_label: para referenciar recursos dentro de la vcn

}

# Internet Gateway: puente que permite salida y entrada hacia internet, es bidireccional 
resource "oci_core_internet_gateway" "igw" {
    
    compartment_id = var.compartment_ocid
    vcn_id = oci_core_vcn.vcn.id # este id es un atributo propio de la vcn
    display_name = "vcn_igw"


} 

# NAT Gateway: permite que recursos privados tengan SALIDA unicamente a internet 
resource "oci_core_nat_gateway" "nat" {
    
    compartment_id = var.compartment_ocid
    vcn_id = oci_core_vcn.vcn.id
    display_name = "vcn_nat"

}

# Routing tables: definen instrucciones de navegación para las subnets


# Public Routing Table: para indicarle a la subred por que "puerta pasar"

resource "oci_core_route_table" "public_rt" {
    compartment_id = var.compartment_ocid
    vcn_id = oci_core_vcn.vcn.id 
    display_name = "public_route" 
    route_rules {
        destination = "0.0.0.0/0" # salida y entrada a todo internet 
        network_entity_id = oci_core_internet_gateway.igw.id
    }

}

# Private Routing Table: para la subred privada, de modo que tenga salida a internet

resource "oci_core_route_table" "private_rt" {

    compartment_id = var.compartment_ocid
    vcn_id = oci_core_vcn.vcn.id
    display_name = "private_route" 
    route_rules {
        destination = "0.0.0.0/0" # SALIDA a todo internet 
        network_entity_id = oci_core_nat_gateway.nat.id # usamos la nat porque es la ruta privada de salida 
    }
}

# Security Lists: son los firewalls de cada subnet. Es una lista de reglas que dicen que trafico entra o sale

# Security List publica: firewall de la subred publica
# deja entrar ssh (22), http (80) y flask (5000) desde cualquier lado, y permite toda la salida

resource "oci_core_security_list" "public_sl" {

    compartment_id = var.compartment_ocid
    vcn_id = oci_core_vcn.vcn.id
    display_name = "public_sl"

    # egress: salida libre hacia cualquier destino
    egress_security_rules {
        destination = "0.0.0.0/0"
        protocol = "all"
    }

    # 22 es el puerto SSH por default 
    ingress_security_rules {
        protocol = "6" # 6 = tcp
        source = "0.0.0.0/0"
        tcp_options {
            min = 22
            max = 22

        # Transmission Control Protocol: Protocolo de transferencia y SUPERVISION de datos fiable. Garantiza entrega, orden e integridad 
        }
    }

    # ingress http (80) para la web
    ingress_security_rules {
        protocol = "6"
        source = "0.0.0.0/0"
        tcp_options {
            min = 80
            max = 80
        }
    }

    # ingress flask (5000) para pruebas
    ingress_security_rules {
        protocol = "6"
        source = "0.0.0.0/0"
        tcp_options {
            min = 5000
            max = 5000
        }
    }

}

# Security List Privada: solo deja entrar a la BD desde la red interna

resource "oci_core_security_list" "private_sl" {

    compartment_id = var.compartment_ocid
    vcn_id = oci_core_vcn.vcn.id
    display_name = "private_sl"

    egress_security_rules {
        destination = "0.0.0.0/0"
        protocol = "all"
    }

    ingress_security_rules {
        protocol = "6" 
        source = "10.0.1.0/24" # solo la subred publica puede entrar
        tcp_options {
            min = 3306 # por defecto mysql usa este puerto
            max = 3306
        }
    }



}

# Subnet Publica: 

resource "oci_core_subnet" "pblc_subnet" {

    cidr_block = "10.0.1.0/24" # el 1 indica el nombre de la subnet
    vcn_id = oci_core_vcn.vcn.id
    compartment_id = var.compartment_ocid
    display_name = "public_subnet"
    
    # le decimos a la subnet que NO prohiba el trafico por IPs publicas
    prohibit_public_ip_on_vnic = false
    route_table_id = oci_core_route_table.public_rt.id
    security_list_ids = [oci_core_security_list.public_sl.id] # conecta la subred con su firewall
    dns_label = "publicsubnet"

}

# Subnet Privada: 

resource "oci_core_subnet" "prvt_subnet" {

    cidr_block = "10.0.2.0/24" # subnet en el octeto 2
    vcn_id = oci_core_vcn.vcn.id
    compartment_id = var.compartment_ocid
    display_name = "private_subnet"

    # prohibimos el trafico por ips publicas
    prohibit_public_ip_on_vnic = true
    route_table_id = oci_core_route_table.private_rt.id
    security_list_ids = [oci_core_security_list.private_sl.id]
    dns_label = "privatesubnet" 

}

