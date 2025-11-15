# App Service Plan para Azure Functions (Consumption Plan = Serverless)
resource "azurerm_service_plan" "functions" {
  name                = "asp-${var.project_name}-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  os_type             = "Linux"
  sku_name            = "Y1" # Consumption (Serverless)
  
  tags = var.tags
}

# Azure Function App - ETL Pipeline
resource "azurerm_linux_function_app" "etl" {
  name                       = "func-${var.project_name}-etl-${var.environment}"
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  service_plan_id            = azurerm_service_plan.functions.id
  storage_account_name       = azurerm_storage_account.functions.name
  storage_account_access_key = azurerm_storage_account.functions.primary_access_key
  
  # Managed Identity para acceso seguro a Key Vault y Storage
  identity {
    type = "SystemAssigned"
  }
  
  site_config {
    application_stack {
      python_version = "3.11"
    }
    
    # Habilitar Application Insights
    application_insights_connection_string = azurerm_application_insights.main.connection_string
    application_insights_key               = azurerm_application_insights.main.instrumentation_key
    
    # CORS para API
    cors {
      allowed_origins = ["https://portal.azure.com"]
    }
  }
  
  app_settings = {
    "FUNCTIONS_WORKER_RUNTIME"       = "python"
    "AzureWebJobsFeatureFlags"       = "EnableWorkerIndexing"
    "DATALAKE_ACCOUNT_NAME"          = azurerm_storage_account.datalake.name
    "KEY_VAULT_URI"                  = azurerm_key_vault.main.vault_uri
    "SYNAPSE_WORKSPACE_NAME"         = azurerm_synapse_workspace.main.name
    "ENVIRONMENT"                    = var.environment
    "ENABLE_ORYX_BUILD"              = "true"
    "SCM_DO_BUILD_DURING_DEPLOYMENT" = "true"
  }
  
  # Integración con VNet
  virtual_network_subnet_id = azurerm_subnet.functions.id
  
  tags = var.tags
}

# Azure Function App - Robo Advisor (Motor de Recomendaciones)
resource "azurerm_linux_function_app" "advisor" {
  name                       = "func-${var.project_name}-advisor-${var.environment}"
  resource_group_name        = azurerm_resource_group.main.name
  location                   = azurerm_resource_group.main.location
  service_plan_id            = azurerm_service_plan.functions.id
  storage_account_name       = azurerm_storage_account.functions.name
  storage_account_access_key = azurerm_storage_account.functions.primary_access_key
  
  identity {
    type = "SystemAssigned"
  }
  
  site_config {
    application_stack {
      python_version = "3.11"
    }
    
    application_insights_connection_string = azurerm_application_insights.main.connection_string
    application_insights_key               = azurerm_application_insights.main.instrumentation_key
    
    cors {
      allowed_origins = ["*"] # Ajustar en producción
    }
  }
  
  app_settings = {
    "FUNCTIONS_WORKER_RUNTIME" = "python"
    "KEY_VAULT_URI"            = azurerm_key_vault.main.vault_uri
    "SYNAPSE_CONNECTION_SECRET" = "@Microsoft.KeyVault(SecretUri=${azurerm_key_vault.main.vault_uri}secrets/synapse-connection-string/)"
    "ENVIRONMENT"              = var.environment
    "ML_MODEL_PATH"            = "models/recommendation_model.pkl"
    "ENABLE_ORYX_BUILD"        = "true"
  }
  
  virtual_network_subnet_id = azurerm_subnet.functions.id
  
  tags = var.tags
}

# Application Insights para monitoreo
resource "azurerm_application_insights" "main" {
  name                = "appi-${var.project_name}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  application_type    = "web"
  retention_in_days   = 90
  
  tags = var.tags
}

# Log Analytics Workspace para Application Insights
resource "azurerm_log_analytics_workspace" "main" {
  name                = "log-${var.project_name}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  sku                 = "PerGB2018"
  retention_in_days   = 30
  
  tags = var.tags
}

# Role Assignment: Key Vault Secrets User para Function ETL
resource "azurerm_role_assignment" "etl_keyvault" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_linux_function_app.etl.identity[0].principal_id
}

# Role Assignment: Key Vault Secrets User para Function Advisor
resource "azurerm_role_assignment" "advisor_keyvault" {
  scope                = azurerm_key_vault.main.id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_linux_function_app.advisor.identity[0].principal_id
}

# Role Assignment: Storage Blob Data Contributor para Function ETL
resource "azurerm_role_assignment" "etl_storage" {
  scope                = azurerm_storage_account.datalake.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_linux_function_app.etl.identity[0].principal_id
}
