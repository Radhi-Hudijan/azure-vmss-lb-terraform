locals {
  first_public_key = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQC+wWK73dCr+jgQOAxNsHAnNNNMEMWOHYEccp6wJm2gotpr9katuF/ZAdou5AaW1C61slRkHRkpRRX9FA9CYBiitZgvCCz+3nWNN7l/Up54Zps/pHWGZLHNJZRYyAB6j5yVLMVHIHriY49d/GZTZVNB8GoJv9Gakwc/fuEZYYl4YDFiGMBP///TzlI4jhiJzjKnEvqPFki5p2ZRJqcbCiF4pJrxUQR/RXqVFQdbRLZgYfJ8xGB878RENq3yQ39d8dVOkq4edbkzwcUmwwwkYVPIoDGsYLaRHnG+To7FvMeyO7xDVQkMKzopTQV8AuKpyvpqu0a9pWOMaiCyDytO7GGN you@me.com"
}

resource "azurerm_linux_virtual_machine_scale_set" "project-vmss" {
  name                = "project-vmss"
  resource_group_name = azurerm_resource_group.autoscale-project-rg.name
  location            = azurerm_resource_group.autoscale-project-rg.location
  sku                 = "Standard_D2ads_v7"
  instances           = 2
  admin_username      = "adminuser"

  custom_data = base64encode(file("${path.module}/user_data.sh"))

  admin_ssh_key {
    username   = "adminuser"
    public_key = local.first_public_key
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }

  os_disk {
    storage_account_type = "Standard_LRS"
    caching              = "ReadWrite"
  }

  network_interface {
    name    = "vmss-nic"
    primary = true

    ip_configuration {
      name                                   = "vmss-ip-config"
      primary                                = true
      subnet_id                              = azurerm_virtual_network.project-vnet.subnet.*.id[0]
      load_balancer_backend_address_pool_ids = [azurerm_lb_backend_address_pool.project-lb-backend-pool.id]
    }
  }

  # ignore changes to the instance property so the vmss is not recreated when the instance count changes
  lifecycle {
    ignore_changes = [instances]
  }
}
