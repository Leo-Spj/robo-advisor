# Resource Group principal
resource "azurerm_resource_group" "main" {
  name     = "rg-${var.project_name}-${var.environment}"
  location = var.location
  tags     = var.tags
}

# Storage Account para Data Lake Gen2
resource "azurerm_storage_account" "datalake" {
  name                     = "st${var.project_name}dl${var.environment}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "GRS"
  account_kind             = "StorageV2"
  is_hns_enabled           = true # Habilita Data Lake Gen2
  
  # Seguridad: Encriptación en reposo
  min_tls_version = "TLS1_2"
  
  # Habilitar encriptación con claves gestionadas
  infrastructure_encryption_enabled = true
  
  blob_properties {
    versioning_enabled = true
    
    delete_retention_policy {
      days = 30
    }
  }
  
  network_rules {
    default_action             = "Deny"
    bypass                     = ["AzureServices"]
    ip_rules                   = var.allowed_ip_ranges
    virtual_network_subnet_ids = [azurerm_subnet.functions.id]
  }
  
  tags = var.tags
}

# Containers para el Data Lake
resource "azurerm_storage_data_lake_gen2_filesystem" "raw" {
  name               = "raw"
  storage_account_id = azurerm_storage_account.datalake.id
  
  properties = {
    description = "Datos crudos desde Core Bancario"
  }
}

resource "azurerm_storage_data_lake_gen2_filesystem" "processed" {
  name               = "processed"
  storage_account_id = azurerm_storage_account.datalake.id
  
  properties = {
    description = "Datos procesados y transformados"
  }
}

resource "azurerm_storage_data_lake_gen2_filesystem" "error" {
  name               = "error"
  storage_account_id = azurerm_storage_account.datalake.id
  
  properties = {
    description = "Archivos con errores de procesamiento"
  }
}

# Storage Account para Azure Functions
resource "azurerm_storage_account" "functions" {
  name                     = "st${var.project_name}fn${var.environment}"
  resource_group_name      = azurerm_resource_group.main.name
  location                 = azurerm_resource_group.main.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  
  min_tls_version = "TLS1_2"
  
  tags = var.tags
}

# Azure Key Vault para gestión de secretos
resource "azurerm_key_vault" "main" {
  name                       = "kv-${var.project_name}-${var.environment}"
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "standard"
  soft_delete_retention_days = 90
  purge_protection_enabled   = true
  
  # Habilitar firewall
  network_acls {
    default_action             = "Deny"
    bypass                     = "AzureServices"
    ip_rules                   = var.allowed_ip_ranges
    virtual_network_subnet_ids = [azurerm_subnet.functions.id]
  }
  
  tags = var.tags
}

# Política de acceso para Managed Identity de Functions
resource "azurerm_key_vault_access_policy" "functions" {
  key_vault_id = azurerm_key_vault.main.id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = azurerm_linux_function_app.etl.identity[0].principal_id
  
  secret_permissions = [
    "Get",
    "List"
  ]
}

# Secreto: Connection String de Synapse
resource "azurerm_key_vault_secret" "synapse_connection" {
  name         = "synapse-connection-string"
  value        = "Server=tcp:${azurerm_synapse_workspace.main.connectivity_endpoint};Database=sqlpool;User ID=${var.synapse_admin_username};Password=${random_password.synapse_admin.result};Encrypt=true;TrustServerCertificate=false;Connection Timeout=30;"
  key_vault_id = azurerm_key_vault.main.id
  
  depends_on = [azurerm_key_vault_access_policy.current_user]
}

# Política de acceso para el usuario actual (necesario para crear secretos)
resource "azurerm_key_vault_access_policy" "current_user" {
  key_vault_id = azurerm_key_vault.main.id
  tenant_id    = data.azurerm_client_config.current.tenant_id
  object_id    = data.azurerm_client_config.current.object_id
  
  secret_permissions = [
    "Get",
    "List",
    "Set",
    "Delete",
    "Purge",
    "Recover"
  ]
}

# Data source para obtener configuración actual
data "azurerm_client_config" "current" {}

# Password aleatorio para Synapse SQL Admin
resource "random_password" "synapse_admin" {
  length           = 24
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
}
