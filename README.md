# Proyecto Final: Asesor Financiero Personalizado (Robo-Advisor)

## 🎯 Descripción del Proyecto

**Problema de Negocio:** Crear una plataforma cloud que analice automáticamente los patrones de gasto de los clientes del banco y les recomiende productos financieros personalizados (inversiones, seguros, créditos), mejorando la fidelización y las ventas cruzadas.

**Solución:** Arquitectura híbrida (On-Premise + Azure Cloud) que integra:
- **Data Lake** para almacenamiento de datos crudos
- **Azure Synapse Analytics** como Data Warehouse con modelo dimensional
- **Azure Functions** (Serverless) para ETL y motor de recomendaciones
- **Azure API Management** para exposición segura de APIs
- **Azure Key Vault** para gestión de secretos
- **CI/CD completo** con Azure DevOps

---

## 📁 Estructura del Proyecto

```
robo-advisor/
├── diagrams/               # Diagramas PlantUML de arquitectura
│   ├── architecture.puml   # Arquitectura completa híbrida
│   ├── data-flow.puml      # Flujo ETL/DataOps
│   ├── data-model.puml     # Modelo dimensional (estrella)
│   └── ci-cd-pipeline.puml # Pipeline DevSecOps
├── infrastructure/         # Terraform (IaC)
│   ├── main.tf            # Configuración principal
│   ├── variables.tf       # Variables parametrizables
│   ├── storage.tf         # Data Lake y Key Vault
│   ├── network.tf         # VNet, Subnets, NSG
│   ├── synapse.tf         # Synapse Analytics
│   ├── functions.tf       # Azure Functions
│   ├── api-management.tf  # API Management
│   └── outputs.tf         # Outputs importantes
├── src/                   # Código fuente
│   ├── etl_function/      # Function App ETL
│   ├── advisor_function/  # Function App Robo-Advisor
│   └── requirements.txt   # Dependencias Python
├── pipelines/             # CI/CD
│   └── azure-pipelines.yml # Pipeline completo
├── sql/                   # Scripts SQL
│   └── create_datawarehouse.sql # Modelo dimensional
├── presentation/          # Presentación del proyecto
└── README.md             # Este archivo
```

---

## 🏗️ Arquitectura del Sistema

### Componentes Principales

#### **On-Premise**
- **Core Bancario (OLTP):** Sistema legacy con transacciones, cuentas y clientes
- **Conexión:** Azure ExpressRoute (privada y encriptada)

#### **Azure Cloud**

**Capa de Seguridad:**
- **Azure Active Directory:** IAM y autenticación (RBAC)
- **Azure Key Vault:** Gestión centralizada de secretos y certificados

**Capa de Datos:**
- **Azure Data Lake Gen2:** Almacenamiento de datos crudos (raw) y procesados
- **Azure Synapse Analytics:** Data Warehouse con modelo dimensional (estrella)
- **Azure Blob Storage:** Almacenamiento de modelos ML

**Capa de Procesamiento (Serverless):**
- **Function ETL:** Orquestación del pipeline DataOps
- **Function Advisor:** Motor de recomendaciones con IA
- **Function ML Scoring:** Análisis de perfiles de riesgo

**Capa de Servicio:**
- **Azure API Management:** Gateway seguro con OAuth 2.0, rate limiting y CORS

---

## 🚀 Guía de Implementación Paso a Paso (macOS)

### Prerrequisitos

Asegúrate de tener instalado:
- macOS (cualquier versión reciente)
- Homebrew
- Terminal con zsh (por defecto en macOS)

### Paso 1: Instalación de Herramientas

```bash
# 1. Instalar Azure CLI
brew install azure-cli

# Verificar instalación
az --version

# 2. Instalar Terraform
brew tap hashicorp/tap
brew install hashicorp/tap/terraform

# Verificar instalación
terraform --version

# 3. Instalar Python 3.11
brew install python@3.11

# Verificar instalación
python3.11 --version

# 4. Instalar Node.js (para Azure Functions Core Tools)
brew install node

# 5. Instalar Azure Functions Core Tools
brew tap azure/functions
brew install azure-functions-core-tools@4

# Verificar instalación
func --version

# 6. Instalar Git (si no lo tienes)
brew install git

# 7. Instalar VS Code (opcional pero recomendado)
brew install --cask visual-studio-code

# 8. Instalar PlantUML para visualizar diagramas
brew install plantuml

# 9. Instalar Graphviz (requerido por PlantUML)
brew install graphviz
```

### Paso 2: Clonar o Descargar el Proyecto

```bash
# Navegar al directorio de trabajo
cd ~/Desktop/gpt

# El proyecto ya está en: ~/Desktop/gpt/robo-advisor
cd robo-advisor

# Verificar estructura
ls -la
```

### Paso 3: Configurar Azure

#### 3.1 Autenticarse en Azure

```bash
# Login en Azure
az login

# Esto abrirá tu navegador para autenticarte
# Una vez autenticado, verás tu lista de suscripciones

# Configurar la suscripción activa
az account list --output table
az account set --subscription "<TU_SUBSCRIPTION_ID>"

# Verificar cuenta actual
az account show --output table
```

#### 3.2 Crear Service Principal para Terraform

```bash
# Crear Service Principal con permisos de Contributor
az ad sp create-for-rbac \
  --name "sp-terraform-roboadvisor" \
  --role Contributor \
  --scopes /subscriptions/<TU_SUBSCRIPTION_ID>

# ⚠️ IMPORTANTE: Guarda el output en un lugar seguro
# Recibirás:
# {
#   "appId": "xxxxx",
#   "displayName": "sp-terraform-roboadvisor",
#   "password": "xxxxx",
#   "tenant": "xxxxx"
# }
```

#### 3.3 Configurar Variables de Entorno

```bash
# Crear archivo de configuración
cat > ~/.azure_robo_advisor << 'EOF'
export ARM_CLIENT_ID="<appId del paso anterior>"
export ARM_CLIENT_SECRET="<password del paso anterior>"
export ARM_SUBSCRIPTION_ID="<tu subscription id>"
export ARM_TENANT_ID="<tenant del paso anterior>"
EOF

# Cargar variables en la sesión actual
source ~/.azure_robo_advisor

# Agregar al perfil de zsh para persistencia
echo 'source ~/.azure_robo_advisor' >> ~/.zshrc
```

### Paso 4: Crear Backend de Terraform (Storage Account)

```bash
# Definir variables
RESOURCE_GROUP="rg-terraform-state"
STORAGE_ACCOUNT="sttfstateroboadvisor"
CONTAINER_NAME="tfstate"
LOCATION="eastus"

# Crear Resource Group
az group create \
  --name $RESOURCE_GROUP \
  --location $LOCATION

# Crear Storage Account
az storage account create \
  --name $STORAGE_ACCOUNT \
  --resource-group $RESOURCE_GROUP \
  --location $LOCATION \
  --sku Standard_LRS \
  --encryption-services blob

# Obtener key del Storage Account
ACCOUNT_KEY=$(az storage account keys list \
  --resource-group $RESOURCE_GROUP \
  --account-name $STORAGE_ACCOUNT \
  --query '[0].value' -o tsv)

# Crear Container
az storage container create \
  --name $CONTAINER_NAME \
  --account-name $STORAGE_ACCOUNT \
  --account-key $ACCOUNT_KEY
```

### Paso 5: Desplegar Infraestructura con Terraform

```bash
# Navegar al directorio de infraestructura
cd infrastructure

# Inicializar Terraform
terraform init

# Validar configuración
terraform validate

# Ver plan de despliegue (sin aplicar cambios)
terraform plan -var="environment=dev" -out=tfplan

# Revisar los recursos que se crearán
# Deberías ver:
# - 1 Resource Group
# - 2 Storage Accounts (Data Lake + Functions)
# - 1 Key Vault
# - 1 Synapse Workspace
# - 2 Function Apps
# - 1 API Management
# - 1 Virtual Network con Subnets
# - Roles y permisos

# Aplicar cambios (crear infraestructura)
terraform apply tfplan

# ⏱️ IMPORTANTE: Este proceso tomará entre 15-30 minutos
# Azure creará todos los recursos

# Una vez completado, ver outputs importantes
terraform output
```

### Paso 6: Visualizar Diagramas de Arquitectura

```bash
# Navegar al directorio de diagramas
cd ../diagrams

# Generar imagen PNG del diagrama de arquitectura
plantuml -tpng architecture.puml

# Generar todos los diagramas
plantuml -tpng *.puml

# Abrir diagrama de arquitectura
open architecture.png

# Abrir diagrama de flujo de datos
open data-flow.png

# Abrir modelo dimensional
open data-model.png

# Abrir pipeline CI/CD
open ci-cd-pipeline.png
```

### Paso 7: Configurar Base de Datos (Synapse Analytics)

```bash
# Obtener información de Synapse desde Terraform outputs
SYNAPSE_WORKSPACE=$(terraform output -raw synapse_workspace_name)
SYNAPSE_ENDPOINT=$(terraform output -raw synapse_endpoint)
SYNAPSE_PASSWORD=$(terraform output -raw synapse_admin_password)

# Conectarse a Synapse usando Azure CLI
# (También puedes usar Azure Data Studio o SSMS)

# Ejecutar script de creación del Data Warehouse
cd ../sql

# Opción 1: Usar Azure CLI (requiere sqlcmd)
# brew install sqlcmd (si no está instalado)

# Opción 2: Usar Azure Portal
# 1. Ve a portal.azure.com
# 2. Busca tu Synapse Workspace
# 3. Ve a "SQL pools" > "Built-in"
# 4. Abre "Query editor"
# 5. Copia y pega el contenido de create_datawarehouse.sql
# 6. Ejecuta el script
```

### Paso 8: Desplegar Funciones Azure (Function Apps)

```bash
# Navegar al directorio de código fuente
cd ../src

# Instalar dependencias de Python localmente (para testing)
python3.11 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt

# Obtener nombres de las Function Apps
FUNCTION_ETL_NAME=$(cd ../infrastructure && terraform output -raw function_etl_name)
FUNCTION_ADVISOR_NAME=$(cd ../infrastructure && terraform output -raw function_advisor_name)

# Deploy Function ETL
cd etl_function
func azure functionapp publish $FUNCTION_ETL_NAME --python

# Deploy Function Advisor
cd ../advisor_function
func azure functionapp publish $FUNCTION_ADVISOR_NAME --python

# Verificar deployment
az functionapp show \
  --name $FUNCTION_ETL_NAME \
  --resource-group rg-roboadvisor-dev \
  --query state
```

### Paso 9: Configurar CI/CD con Azure DevOps

#### 9.1 Crear Proyecto en Azure DevOps

```bash
# Opción 1: Interfaz web
# 1. Ve a https://dev.azure.com
# 2. Crea una nueva organización (si no tienes una)
# 3. Crea un nuevo proyecto llamado "robo-advisor"
# 4. Elige "Git" como control de versiones

# Opción 2: CLI
az devops project create \
  --name robo-advisor \
  --organization https://dev.azure.com/<TU_ORG> \
  --source-control git \
  --visibility private
```

#### 9.2 Configurar Repositorio

```bash
# Inicializar Git en el proyecto
cd ~/Desktop/gpt/robo-advisor
git init

# Crear .gitignore
cat > .gitignore << 'EOF'
# Python
__pycache__/
*.py[cod]
.venv/
.env

# Terraform
.terraform/
*.tfstate
*.tfstate.backup
tfplan

# Azure
local.settings.json

# macOS
.DS_Store

# IDE
.vscode/
.idea/
EOF

# Agregar archivos al repo
git add .
git commit -m "Initial commit: Robo-Advisor project"

# Conectar con Azure DevOps
git remote add origin https://dev.azure.com/<TU_ORG>/robo-advisor/_git/robo-advisor

# Push inicial
git push -u origin main
```

#### 9.3 Configurar Pipeline

```bash
# En Azure DevOps (web):
# 1. Ve a Pipelines > Create Pipeline
# 2. Selecciona "Azure Repos Git"
# 3. Selecciona tu repositorio "robo-advisor"
# 4. Selecciona "Existing Azure Pipelines YAML file"
# 5. Ruta: /pipelines/azure-pipelines.yml
# 6. Click en "Run"

# Crear Variable Group para secretos
az pipelines variable-group create \
  --name robo-advisor-secrets \
  --variables \
    ARM_CLIENT_ID=$ARM_CLIENT_ID \
    ARM_CLIENT_SECRET=$ARM_CLIENT_SECRET \
    ARM_SUBSCRIPTION_ID=$ARM_SUBSCRIPTION_ID \
    ARM_TENANT_ID=$ARM_TENANT_ID \
  --project robo-advisor \
  --organization https://dev.azure.com/<TU_ORG>
```

### Paso 10: Probar la Solución

#### 10.1 Probar Function ETL

```bash
# Subir archivo de prueba al Data Lake
STORAGE_ACCOUNT=$(cd infrastructure && terraform output -raw datalake_name)

# Crear archivo JSON de prueba
cat > transactions_test.json << 'EOF'
[
  {
    "transaccion_id": "TXN001",
    "cliente_id": "CLI001",
    "cuenta_id": "ACC001",
    "monto": 250.50,
    "tipo_transaccion": "debito",
    "fecha": "2024-11-13 10:30:00",
    "descripcion": "Supermercado Walmart"
  },
  {
    "transaccion_id": "TXN002",
    "cliente_id": "CLI001",
    "cuenta_id": "ACC001",
    "monto": 85.00,
    "tipo_transaccion": "debito",
    "fecha": "2024-11-13 14:20:00",
    "descripcion": "Uber viaje"
  }
]
EOF

# Subir archivo al Data Lake (trigger automático de la función)
az storage blob upload \
  --account-name $STORAGE_ACCOUNT \
  --container-name raw/transactions \
  --name transactions_test.json \
  --file transactions_test.json \
  --auth-mode login

# Ver logs de la función
az functionapp log tail \
  --name $FUNCTION_ETL_NAME \
  --resource-group rg-roboadvisor-dev
```

#### 10.2 Probar API de Recomendaciones

```bash
# Obtener URL del API Management
APIM_URL=$(cd infrastructure && terraform output -raw api_management_gateway_url)

# Obtener Function Key (necesaria para autenticación)
FUNCTION_KEY=$(az functionapp keys list \
  --name $FUNCTION_ADVISOR_NAME \
  --resource-group rg-roboadvisor-dev \
  --query "functionKeys.default" -o tsv)

# Hacer llamada a la API
curl -X GET \
  "${APIM_URL}/advisor/recommendations/CLI001" \
  -H "x-functions-key: ${FUNCTION_KEY}" \
  -H "Content-Type: application/json" \
  | jq .

# Deberías recibir algo como:
# {
#   "user_id": "CLI001",
#   "nombre": "Juan Pérez García",
#   "perfil": {...},
#   "analisis": {...},
#   "recomendaciones": [...]
# }
```

### Paso 11: Monitoreo y Observabilidad

```bash
# Ver métricas de Application Insights
az monitor app-insights component show \
  --app appi-roboadvisor-dev \
  --resource-group rg-roboadvisor-dev

# Abrir Application Insights en el portal
INSIGHTS_ID=$(az monitor app-insights component show \
  --app appi-roboadvisor-dev \
  --resource-group rg-roboadvisor-dev \
  --query id -o tsv)

echo "Abrir: https://portal.azure.com/#@/resource${INSIGHTS_ID}"

# Queries útiles en Log Analytics:
# - Errores: `traces | where severityLevel >= 3`
# - Requests: `requests | summarize count() by bin(timestamp, 5m)`
# - Performance: `requests | summarize avg(duration) by name`
```

---

## 📊 Decisiones de Arquitectura Justificadas

### 1. **Arquitectura Híbrida (On-Premise + Cloud)**
**Decisión:** Mantener Core Bancario on-premise, procesamiento en cloud.
**Justificación:**
- Cumplimiento regulatorio (datos sensibles permanecen on-premise)
- Flexibilidad para innovación en cloud sin tocar sistemas legacy
- Reducción de riesgo (migración gradual)

### 2. **Azure Data Lake Gen2 (Hierarchical Namespace)**
**Decisión:** Usar ADLS Gen2 en lugar de Blob Storage estándar.
**Justificación:**
- Performance superior para operaciones analíticas
- Compatibilidad con HDFS (portabilidad)
- Gestión de permisos a nivel de archivo/directorio

### 3. **Azure Functions (Serverless)**
**Decisión:** Usar Functions en lugar de VMs o AKS.
**Justificación:**
- **Cost-Effectiveness:** Pago por ejecución (no por tiempo de idle)
- **Escalabilidad automática:** De 0 a N instancias según demanda
- **Sin gestión de infraestructura:** Azure maneja patching y updates
- **Caso de uso:** Procesamiento de eventos (ETL trigger) y APIs HTTP

### 4. **Azure Synapse Analytics (en lugar de SQL Database)**
**Decisión:** Data Warehouse dedicado para analítica.
**Justificación:**
- **OLAP optimizado:** Columnstore indexes, MPP (Massively Parallel Processing)
- **Escalabilidad:** Separación de almacenamiento y compute
- **Integración:** Nativa con Data Lake y Spark

### 5. **Modelo Dimensional Estrella**
**Decisión:** Esquema de estrella con Fact_Transacciones central.
**Justificación:**
- **Simplicidad:** Fácil de entender y consultar para analistas de negocio
- **Performance:** Joins sencillos, ideal para agregaciones (ROLLUP, CUBE)
- **Flexibilidad:** Agregar dimensiones sin afectar la fact table

### 6. **SCD Tipo 2 en Dim_Cliente**
**Decisión:** Mantener historial de cambios en segmento y perfil de riesgo.
**Justificación:**
- Análisis temporal ("¿Cómo era el perfil del cliente hace 6 meses?")
- Cumplimiento regulatorio (auditoría de cambios)
- Calidad de recomendaciones (considerar evolución del cliente)

### 7. **Azure API Management (no exponer Functions directamente)**
**Decisión:** Gateway API centralizado.
**Justificación:**
- **Seguridad:** OAuth 2.0, rate limiting, IP whitelisting
- **Abstracción:** Cambiar backend sin afectar consumidores
- **Monitoreo:** Métricas y logging centralizado
- **Transformación:** Normalizar respuestas

### 8. **Azure Key Vault para Secretos**
**Decisión:** No hardcodear connection strings.
**Justificación:**
- **Seguridad:** Encriptación en reposo y en tránsito
- **Rotación automática:** De contraseñas y certificados
- **Auditoría:** Logs de acceso a secretos
- **Integración:** Managed Identity (sin credenciales en código)

### 9. **VNet Integration para Functions**
**Decisión:** Functions dentro de una VNet privada.
**Justificación:**
- **Aislamiento de red:** Tráfico privado entre servicios
- **Seguridad:** Reducción de superficie de ataque
- **Cumplimiento:** Requerimiento común en banca

### 10. **CI/CD con Blue-Green Deployment**
**Decisión:** Deployment gradual con slot swap.
**Justificación:**
- **Zero Downtime:** Swap instantáneo entre staging y production
- **Rollback rápido:** Revertir en segundos si hay problemas
- **Testing en producción:** Validar en ambiente idéntico antes de liberar

---

## 🔒 Consideraciones de Seguridad y Compliance

### Seguridad Implementada

#### 1. **IAM y RBAC (Identity and Access Management)**
- **Managed Identity:** Las Functions y Synapse usan identidades gestionadas (sin passwords)
- **Principio de Mínimo Privilegio:** Roles específicos por servicio
  - Function ETL: Storage Blob Data Contributor, Key Vault Secrets User
  - Function Advisor: Key Vault Secrets User, SQL DB Contributor
- **Azure AD Integration:** Autenticación y autorización centralizada

#### 2. **Encriptación**
- **En Tránsito:**
  - TLS 1.3 para todas las conexiones (ExpressRoute, HTTPS)
  - No se permite tráfico HTTP
- **En Reposo:**
  - Storage Accounts: Infrastructure Encryption habilitada
  - Synapse: Transparent Data Encryption (TDE)
  - Key Vault: Claves gestionadas por Microsoft (opción de BYOK disponible)

#### 3. **Network Security**
- **Network Security Groups (NSG):** Reglas restrictivas en subnets
- **Private Endpoints:** Comunicación privada entre servicios
- **Service Endpoints:** Storage y Key Vault accesibles solo desde VNet
- **Firewall:** Storage y Key Vault con default action "Deny"

#### 4. **DevSecOps**
- **Pipeline de Seguridad:**
  - Linting (Flake8) para código limpio
  - Security scanning (Bandit) para vulnerabilidades en Python
  - Dependency check (Safety) para librerías con CVEs
  - Container scanning (Trivy) para imágenes Docker
- **Aprobaciones Manuales:** Deployment a producción requiere autorización
- **Secrets Management:** Variables sensibles en Azure Key Vault, no en código

#### 5. **Monitoring y Alertas**
- **Application Insights:** Telemetría completa de errores y performance
- **Log Analytics:** Centralización de logs
- **Alertas proactivas:** Notificaciones automáticas ante anomalías

### Compliance

#### PCI-DSS
- ✅ Encriptación de datos de tarjetas
- ✅ Control de acceso basado en roles
- ✅ Monitoreo y auditoría de accesos
- ✅ Network segmentation

#### GDPR
- ✅ Anonimización de datos (modelos ML)
- ✅ Right to be forgotten (soft delete en BD)
- ✅ Data residency (selección de región Azure)
- ✅ Auditoría de acceso a datos personales

---

## 📈 Beneficios de la Solución

### Para el Negocio
1. **Aumento de Ventas Cruzadas:** Recomendaciones personalizadas incrementan conversión
2. **Mejora de Fidelización:** Experiencia proactiva y relevante
3. **Reducción de Costos:** Serverless = pago por uso, no por capacidad
4. **Time-to-Market:** Despliegues automáticos en minutos

### Para TI
1. **Escalabilidad Automática:** Sin intervención manual
2. **Alta Disponibilidad:** 99.95% SLA de Azure
3. **Observabilidad:** Visibilidad completa del sistema
4. **Mantenimiento Reducido:** Azure gestiona infraestructura

### Para Clientes
1. **Personalización:** Recomendaciones basadas en su comportamiento real
2. **Disponibilidad 24/7:** APIs siempre accesibles
3. **Seguridad:** Protección de datos financieros

---

## 🧪 Testing

```bash
# Ejecutar tests unitarios localmente
cd src
source .venv/bin/activate
pytest tests/ --cov=advisor_function --cov-report=html

# Abrir reporte de cobertura
open htmlcov/index.html

# Tests de integración (requiere infraestructura desplegada)
pytest tests/integration/ --env=dev
```

---

## 🧹 Limpieza de Recursos (Destroy)

⚠️ **CUIDADO:** Esto eliminará TODOS los recursos de Azure.

```bash
# Navegar a directorio de infraestructura
cd infrastructure

# Ver recursos que se eliminarán
terraform plan -destroy -var="environment=dev"

# Destruir infraestructura
terraform destroy -var="environment=dev" -auto-approve

# Eliminar backend de Terraform (opcional)
az group delete --name rg-terraform-state --yes --no-wait
```

---

## 📚 Referencias y Recursos

### Documentación Oficial
- [Azure Architecture Center](https://learn.microsoft.com/en-us/azure/architecture/)
- [Azure Functions Best Practices](https://learn.microsoft.com/en-us/azure/azure-functions/functions-best-practices)
- [Synapse Analytics](https://learn.microsoft.com/en-us/azure/synapse-analytics/)
- [Terraform Azure Provider](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs)

### Cursos y Certificaciones
- AZ-900: Azure Fundamentals
- AZ-204: Developing Solutions for Microsoft Azure
- DP-203: Data Engineering on Microsoft Azure

---

## 👥 Autor

**Leonardo Espejo Moya**
- Proyecto Final - Curso TI Aplicada a Banca Digital
- Noviembre 2025

---

## 📄 Licencia

Este proyecto es de uso educativo para el curso de TI Aplicada a Banca Digital.

---

## 🆘 Soporte y Troubleshooting

### Problemas Comunes

#### Error: "Terraform state lock"
```bash
# Desbloquear state (solo si estás seguro)
terraform force-unlock <LOCK_ID>
```

#### Error: "Function deployment failed"
```bash
# Ver logs de deployment
az functionapp deployment list-publishing-profiles \
  --name <FUNCTION_NAME> \
  --resource-group <RG_NAME>

# Reiniciar Function App
az functionapp restart \
  --name <FUNCTION_NAME> \
  --resource-group <RG_NAME>
```

#### Error: "Cannot connect to Synapse"
```bash
# Verificar firewall rules
az synapse workspace firewall-rule list \
  --workspace-name <SYNAPSE_NAME> \
  --resource-group <RG_NAME>

# Agregar tu IP
az synapse workspace firewall-rule create \
  --name AllowMyIP \
  --workspace-name <SYNAPSE_NAME> \
  --resource-group <RG_NAME> \
  --start-ip-address <TU_IP> \
  --end-ip-address <TU_IP>
```

---

**¡Éxito con tu proyecto! 🚀**
