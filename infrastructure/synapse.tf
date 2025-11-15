# Azure Synapse Analytics Workspace
resource "azurerm_synapse_workspace" "main" {
  name                                 = "synapse-${var.project_name}-${var.environment}"
  resource_group_name                  = azurerm_resource_group.main.name
  location                             = azurerm_resource_group.main.location
  storage_data_lake_gen2_filesystem_id = azurerm_storage_data_lake_gen2_filesystem.processed.id
  sql_administrator_login              = var.synapse_admin_username
  sql_administrator_login_password     = random_password.synapse_admin.result
  
  # Managed Identity para acceso a recursos
  identity {
    type = "SystemAssigned"
  }
  
  # Azure AD Authentication
  aad_admin {
    login     = "AzureAD Admin"
    object_id = data.azurerm_client_config.current.object_id
    tenant_id = data.azurerm_client_config.current.tenant_id
  }
  
  tags = var.tags
}

# Firewall rule para permitir acceso desde Azure services
resource "azurerm_synapse_firewall_rule" "allow_azure_services" {
  name                 = "AllowAllWindowsAzureIps"
  synapse_workspace_id = azurerm_synapse_workspace.main.id
  start_ip_address     = "0.0.0.0"
  end_ip_address       = "0.0.0.0"
}

# Firewall rule para IPs permitidas
resource "azurerm_synapse_firewall_rule" "allowed_ips" {
  count                = length(var.allowed_ip_ranges) > 0 ? 1 : 0
  name                 = "AllowedClientIPs"
  synapse_workspace_id = azurerm_synapse_workspace.main.id
  start_ip_address     = "0.0.0.0"  # Ajustar según rangos reales
  end_ip_address       = "255.255.255.255"  # Ajustar según rangos reales
}

# SQL Pool (Dedicated) - comentado por costos, descomentar para producción
# resource "azurerm_synapse_sql_pool" "main" {
#   name                 = "sqlpool${var.environment}"
#   synapse_workspace_id = azurerm_synapse_workspace.main.id
#   sku_name             = "DW100c"
#   create_mode          = "Default"
#   
#   tags = var.tags
# }

# Spark Pool para procesamiento de Big Data
resource "azurerm_synapse_spark_pool" "main" {
  name                 = "sparkpool${var.environment}"
  synapse_workspace_id = azurerm_synapse_workspace.main.id
  node_size_family     = "MemoryOptimized"
  node_size            = "Small"
  node_count           = 3
  
  auto_scale {
    max_node_count = 10
    min_node_count = 3
  }
  
  auto_pause {
    delay_in_minutes = 15
  }
  
  spark_version = "3.3"
  
  tags = var.tags
}

# Role Assignment: Storage Blob Data Contributor para Synapse MI
resource "azurerm_role_assignment" "synapse_storage" {
  scope                = azurerm_storage_account.datalake.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_synapse_workspace.main.identity[0].principal_id
}
