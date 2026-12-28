output "resource_group_name" {
  description = "Existing Azure resource group"
  value       = data.azurerm_resource_group.existing.name
}

output "virtual_network_id" {
  description = "Virtual network resource ID"
  value       = azurerm_virtual_network.main.id
}

output "subnet_id" {
  description = "Subnet resource ID"
  value       = azurerm_subnet.main.id
}

output "network_security_group_id" {
  description = "Network security group resource ID"
  value       = azurerm_network_security_group.main.id
}

output "public_ip_address" {
  description = "VM public IP address"
  value       = azurerm_public_ip.main.ip_address
}

output "virtual_machine_id" {
  description = "Linux VM resource ID"
  value       = azurerm_linux_virtual_machine.main.id
}

output "virtual_machine_name" {
  description = "Linux VM name"
  value       = azurerm_linux_virtual_machine.main.name
}
