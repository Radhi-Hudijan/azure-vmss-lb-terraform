resource "azurerm_resource_group" "autoscale-project-rg" {
  name     = "autoscale-project-rg"
  location = var.location
}

resource "azurerm_network_security_group" "project-nsg" {
  name                = "project-nsg"
  location            = azurerm_resource_group.autoscale-project-rg.location
  resource_group_name = azurerm_resource_group.autoscale-project-rg.name
    security_rule {
        name                       = "Allow-HTTP"
        priority                   = 100
        direction                  = "Inbound"
        access                     = "Allow"
        protocol                   = "Tcp"
        source_port_range          = "*"
        destination_port_range     = "80"
        source_address_prefix      = "*"
        destination_address_prefix = "*"
    }

    security_rule {
        name                       = "Allow-HTTPS"
        priority                   = 101
        direction                  = "Inbound"
        access                     = "Allow"
        protocol                   = "Tcp"
        source_port_range          = "*"
        destination_port_range     = "443"
        source_address_prefix      = "*"
        destination_address_prefix = "*"
    }

    # allow SSH from a specific IP address
    security_rule {
        name                       = "Allow-SSH"
        priority                   = 102
        direction                  = "Inbound"
        access                     = "Allow"
        protocol                   = "Tcp"
        source_port_range          = "*"
        destination_port_range     = "22"
        source_address_prefix      = "*"
        destination_address_prefix = "*"    
    }
}

# virtual network + subnet + network security group association
resource "azurerm_virtual_network" "project-vnet" {
  name                = "project-vnet"
  location            = azurerm_resource_group.autoscale-project-rg.location
  resource_group_name = azurerm_resource_group.autoscale-project-rg.name
  address_space       = ["10.0.0.0/16"]


  subnet {
    name             = "project-subnet2"
    address_prefixes = ["10.0.2.0/24"]
    security_group   = azurerm_network_security_group.project-nsg.id
  }

  tags = {
    environment = var.environment
  }
}

# public IP address for the load balancer




# Load balancer with frontend IP configuration and backend pool



