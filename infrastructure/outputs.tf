# Outputs importantes para referencia y configuración

output "resource_group_name" {
  description = "Nombre del Resource Group"
  value       = azurerm_resource_group.main.name
}

output "datalake_name" {
  description = "Nombre del Data Lake Storage Account"
  value       = azurerm_storage_account.datalake.name
}

output "datalake_primary_endpoint" {
  description = "Endpoint principal del Data Lake"
  value       = azurerm_storage_account.datalake.primary_dfs_endpoint
}

output "synapse_workspace_name" {
  description = "Nombre del Synapse Workspace"
  value       = azurerm_synapse_workspace.main.name
}

output "synapse_endpoint" {
  description = "Endpoint de conectividad de Synapse"
  value       = azurerm_synapse_workspace.main.connectivity_endpoint
}

output "key_vault_uri" {
  description = "URI del Key Vault"
  value       = azurerm_key_vault.main.vault_uri
  sensitive   = true
}

output "function_etl_name" {
  description = "Nombre de la Function App ETL"
  value       = azurerm_linux_function_app.etl.name
}

output "function_etl_url" {
  description = "URL de la Function App ETL"
  value       = "https://${azurerm_linux_function_app.etl.default_hostname}"
}

output "function_advisor_name" {
  description = "Nombre de la Function App Advisor"
  value       = azurerm_linux_function_app.advisor.name
}

output "function_advisor_url" {
  description = "URL de la Function App Advisor"
  value       = "https://${azurerm_linux_function_app.advisor.default_hostname}"
}

output "api_management_gateway_url" {
  description = "URL del API Management Gateway"
  value       = azurerm_api_management.main.gateway_url
}

output "application_insights_instrumentation_key" {
  description = "Instrumentation Key de Application Insights"
  value       = azurerm_application_insights.main.instrumentation_key
  sensitive   = true
}

output "application_insights_connection_string" {
  description = "Connection String de Application Insights"
  value       = azurerm_application_insights.main.connection_string
  sensitive   = true
}

output "synapse_admin_password" {
  description = "Password del administrador de Synapse (almacenar en lugar seguro)"
  value       = random_password.synapse_admin.result
  sensitive   = true
}

# Comando útil para ver outputs sensibles
# terraform output -json | jq
