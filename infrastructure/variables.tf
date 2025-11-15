# Variables de configuración para el proyecto Robo-Advisor

variable "project_name" {
  description = "Nombre del proyecto"
  type        = string
  default     = "roboadvisor"
}

variable "environment" {
  description = "Ambiente de despliegue (dev, staging, prod)"
  type        = string
  default     = "dev"
  
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "El ambiente debe ser: dev, staging o prod."
  }
}

variable "location" {
  description = "Región de Azure"
  type        = string
  default     = "eastus"
}

variable "tags" {
  description = "Tags comunes para todos los recursos"
  type        = map(string)
  default = {
    Project     = "Robo-Advisor"
    ManagedBy   = "Terraform"
    Environment = "dev"
    CostCenter  = "IT-Banking"
    Compliance  = "PCI-DSS"
  }
}

variable "synapse_admin_username" {
  description = "Usuario administrador de Synapse"
  type        = string
  default     = "sqladmin"
  sensitive   = true
}

variable "allowed_ip_ranges" {
  description = "Rangos IP permitidos para acceso"
  type        = list(string)
  default     = ["0.0.0.0/0"] # En producción, restringir a IPs específicas
}
