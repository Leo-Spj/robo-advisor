# Azure API Management
resource "azurerm_api_management" "main" {
  name                = "apim-${var.project_name}-${var.environment}"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  publisher_name      = "Banco Digital"
  publisher_email     = "devops@bancodigital.com"
  
  sku_name = "Consumption_0" # Para desarrollo; usar Premium en producción
  
  identity {
    type = "SystemAssigned"
  }
  
  tags = var.tags
}

# API para Robo-Advisor
resource "azurerm_api_management_api" "advisor" {
  name                = "robo-advisor-api"
  resource_group_name = azurerm_resource_group.main.name
  api_management_name = azurerm_api_management.main.name
  revision            = "1"
  display_name        = "Robo-Advisor API"
  path                = "advisor"
  protocols           = ["https"]
  
  service_url = "https://${azurerm_linux_function_app.advisor.default_hostname}/api"
  
  subscription_required = true
  
  import {
    content_format = "openapi+json"
    content_value = jsonencode({
      openapi = "3.0.0"
      info = {
        title   = "Robo-Advisor API"
        version = "1.0.0"
        description = "API para recomendaciones financieras personalizadas"
      }
      paths = {
        "/recommendations/{userId}" = {
          get = {
            summary     = "Obtener recomendaciones para un usuario"
            operationId = "getRecommendations"
            parameters = [{
              name     = "userId"
              in       = "path"
              required = true
              schema = {
                type = "string"
              }
            }]
            responses = {
              "200" = {
                description = "Recomendaciones generadas exitosamente"
              }
            }
          }
        }
      }
    })
  }
}

# Política de rate limiting y autenticación
resource "azurerm_api_management_api_policy" "advisor" {
  api_name            = azurerm_api_management_api.advisor.name
  api_management_name = azurerm_api_management.main.name
  resource_group_name = azurerm_resource_group.main.name
  
  xml_content = <<XML
<policies>
  <inbound>
    <base />
    <!-- Rate Limiting: 100 llamadas por minuto -->
    <rate-limit calls="100" renewal-period="60" />
    
    <!-- Validación de JWT Token (OAuth 2.0) -->
    <validate-jwt header-name="Authorization" failed-validation-httpcode="401">
      <openid-config url="https://login.microsoftonline.com/${data.azurerm_client_config.current.tenant_id}/v2.0/.well-known/openid-configuration" />
      <audiences>
        <audience>api://${azurerm_api_management.main.name}</audience>
      </audiences>
    </validate-jwt>
    
    <!-- CORS -->
    <cors allow-credentials="false">
      <allowed-origins>
        <origin>https://app.bancodigital.com</origin>
      </allowed-origins>
      <allowed-methods>
        <method>GET</method>
        <method>POST</method>
      </allowed-methods>
      <allowed-headers>
        <header>*</header>
      </allowed-headers>
    </cors>
    
    <!-- Logging a Application Insights -->
    <set-header name="X-Request-Id" exists-action="skip">
      <value>@(Guid.NewGuid().ToString())</value>
    </set-header>
  </inbound>
  <backend>
    <base />
  </backend>
  <outbound>
    <base />
    <!-- Agregar headers de seguridad -->
    <set-header name="X-Content-Type-Options" exists-action="override">
      <value>nosniff</value>
    </set-header>
    <set-header name="X-Frame-Options" exists-action="override">
      <value>DENY</value>
    </set-header>
    <set-header name="Strict-Transport-Security" exists-action="override">
      <value>max-age=31536000; includeSubDomains</value>
    </set-header>
  </outbound>
  <on-error>
    <base />
  </on-error>
</policies>
XML
}

# Product para agrupar APIs
resource "azurerm_api_management_product" "banking" {
  product_id            = "banking-apis"
  api_management_name   = azurerm_api_management.main.name
  resource_group_name   = azurerm_resource_group.main.name
  display_name          = "Banking APIs"
  description           = "APIs para servicios bancarios digitales"
  subscription_required = true
  approval_required     = true
  published             = true
  
  terms = "Uso exclusivo para aplicaciones autorizadas del banco."
}

# Asociar API con Product
resource "azurerm_api_management_product_api" "advisor" {
  api_name            = azurerm_api_management_api.advisor.name
  product_id          = azurerm_api_management_product.banking.product_id
  api_management_name = azurerm_api_management.main.name
  resource_group_name = azurerm_resource_group.main.name
}
