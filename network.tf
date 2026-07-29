resource "random_pet" "lb_hostname" {
}

resource "azurerm_resource_group" "autoscale-project-rg" {
  name     = "autoscale-project-rg"
  location = var.allowed_location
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
      source_address_prefix      = "AzureLoadBalancer"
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
      source_address_prefix      = "AzureLoadBalancer"
      destination_address_prefix = "*"
    }

    # allow http and https traffic from the internet
      security_rule {
      name                       = "Allow-HTTP-HTTPS"
      priority                   = 103
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_ranges    = ["80", "443"]
      source_address_prefix      = "internet"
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
resource "azurerm_public_ip" "lb_public_ip" {
  name                = "PublicIPForLB"
  location            = azurerm_resource_group.autoscale-project-rg.location
  resource_group_name = azurerm_resource_group.autoscale-project-rg.name
  allocation_method   = "Static"
  zones               = ["1", "2", "3"]
  domain_name_label   = "project-lb-${var.environment}-${random_pet.lb_hostname.id}"
}


# Load balancer with frontend IP configuration and backend pool
resource "azurerm_lb" "project-lb" {
  name                = "ProjectLoadBalancer"
  location            = azurerm_resource_group.autoscale-project-rg.location
  resource_group_name = azurerm_resource_group.autoscale-project-rg.name

  frontend_ip_configuration {
    name                 = "PublicIPAddress"
    public_ip_address_id = azurerm_public_ip.lb_public_ip.id
  }
}

# load balancer backend address pool
resource "azurerm_lb_backend_address_pool" "project-lb-backend-pool" {
  loadbalancer_id = azurerm_lb.project-lb.id
  name            = "BackEndAddressPool"
}

# load balancer health probe
resource "azurerm_lb_probe" "project-lb-health-probe" {
  loadbalancer_id = azurerm_lb.project-lb.id
  name            = "http-probe"
  protocol        = "Http"
  port            = 80
    request_path    = "/"
}

# load balancer rule
resource "azurerm_lb_rule" "project-lb-rule" {
  loadbalancer_id                = azurerm_lb.project-lb.id
  name                           = "LBRule"
  protocol                       = "Tcp"
  frontend_port                  = 80
  backend_port                   = 80
  frontend_ip_configuration_name = azurerm_lb.project-lb.frontend_ip_configuration[0].name
  backend_address_pool_ids       = [azurerm_lb_backend_address_pool.project-lb-backend-pool.id]
}


# Nat Gateway for outbound connectivity
resource "azurerm_public_ip" "nat_public_ip" {
  name                = "NatGatewayPublicIP"
  location            = azurerm_resource_group.autoscale-project-rg.location
  resource_group_name = azurerm_resource_group.autoscale-project-rg.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

resource "azurerm_nat_gateway" "nat_gateway" {
  name                = "NatGateway"
  location            = azurerm_resource_group.autoscale-project-rg.location
  resource_group_name = azurerm_resource_group.autoscale-project-rg.name
  sku_name            = "Standard"
}

resource "azurerm_subnet_nat_gateway_association" "nat_gateway_subnet_association" {
  subnet_id      = azurerm_virtual_network.project-vnet.subnet.*.id[0]
  nat_gateway_id = azurerm_nat_gateway.nat_gateway.id
}

resource "azurerm_nat_gateway_public_ip_association" "nat_gateway_public_ip_association" {
  nat_gateway_id       = azurerm_nat_gateway.nat_gateway.id
  public_ip_address_id = azurerm_public_ip.nat_public_ip.id
}