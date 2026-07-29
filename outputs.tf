# load balancer public IP address
output "load_balancer_public_ip" {
  description = "The public IP address of the load balancer"
  value       = azurerm_public_ip.lb_public_ip.ip_address
}

output "load_balancer_frontend_ip_configuration_ip" {
  description = "The frontend IP configuration of the load balancer"
  value       = azurerm_lb.project-lb.frontend_ip_configuration[0].public_ip_address_id
}