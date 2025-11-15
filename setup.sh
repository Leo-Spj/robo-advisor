#!/bin/zsh

# ====================================
# Script de Instalación Rápida
# Proyecto: Robo-Advisor en Azure
# OS: macOS con Homebrew y zsh
# ====================================

set -e  # Salir si hay error

echo "╔════════════════════════════════════════════════════════════╗"
echo "║   Instalación Automática - Robo-Advisor Azure             ║"
echo "║   Proyecto Final: TI Aplicada a Banca Digital             ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo ""

# Colores para output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Función para logging
log_success() {
    echo "${GREEN}✓${NC} $1"
}

log_warning() {
    echo "${YELLOW}⚠${NC} $1"
}

log_error() {
    echo "${RED}✗${NC} $1"
}

log_info() {
    echo "ℹ $1"
}

# ====================================
# 1. Verificar Homebrew
# ====================================
echo ""
log_info "Verificando Homebrew..."

if ! command -v brew &> /dev/null; then
    log_warning "Homebrew no encontrado. Instalando..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    
    # Agregar a PATH (para M1/M2 Macs)
    if [[ $(uname -m) == 'arm64' ]]; then
        echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> ~/.zshrc
        eval "$(/opt/homebrew/bin/brew shellenv)"
    fi
    
    log_success "Homebrew instalado"
else
    log_success "Homebrew ya instalado ($(brew --version | head -n1))"
fi

# Actualizar Homebrew
log_info "Actualizando Homebrew..."
brew update > /dev/null 2>&1
log_success "Homebrew actualizado"

# ====================================
# 2. Instalar Azure CLI
# ====================================
echo ""
log_info "Instalando Azure CLI..."

if command -v az &> /dev/null; then
    log_success "Azure CLI ya instalado ($(az version --query '\"azure-cli\"' -o tsv))"
else
    brew install azure-cli
    log_success "Azure CLI instalado"
fi

# ====================================
# 3. Instalar Terraform
# ====================================
echo ""
log_info "Instalando Terraform..."

if command -v terraform &> /dev/null; then
    log_success "Terraform ya instalado ($(terraform version | head -n1))"
else
    brew tap hashicorp/tap
    brew install hashicorp/tap/terraform
    log_success "Terraform instalado"
fi

# ====================================
# 4. Instalar Python 3.11
# ====================================
echo ""
log_info "Instalando Python 3.11..."

if command -v python3.11 &> /dev/null; then
    log_success "Python 3.11 ya instalado ($(python3.11 --version))"
else
    brew install python@3.11
    log_success "Python 3.11 instalado"
fi

# ====================================
# 5. Instalar Node.js
# ====================================
echo ""
log_info "Instalando Node.js..."

if command -v node &> /dev/null; then
    log_success "Node.js ya instalado ($(node --version))"
else
    brew install node
    log_success "Node.js instalado"
fi

# ====================================
# 6. Instalar Azure Functions Core Tools
# ====================================
echo ""
log_info "Instalando Azure Functions Core Tools..."

if command -v func &> /dev/null; then
    log_success "Azure Functions Core Tools ya instalado ($(func --version))"
else
    brew tap azure/functions
    brew install azure-functions-core-tools@4
    log_success "Azure Functions Core Tools instalado"
fi

# ====================================
# 7. Instalar Git
# ====================================
echo ""
log_info "Instalando Git..."

if command -v git &> /dev/null; then
    log_success "Git ya instalado ($(git --version))"
else
    brew install git
    log_success "Git instalado"
fi

# ====================================
# 8. Instalar PlantUML y Graphviz
# ====================================
echo ""
log_info "Instalando PlantUML y Graphviz..."

if command -v plantuml &> /dev/null; then
    log_success "PlantUML ya instalado"
else
    brew install plantuml
    log_success "PlantUML instalado"
fi

if command -v dot &> /dev/null; then
    log_success "Graphviz ya instalado"
else
    brew install graphviz
    log_success "Graphviz instalado"
fi

# ====================================
# 9. Instalar herramientas opcionales útiles
# ====================================
echo ""
log_info "Instalando herramientas adicionales..."

# jq para manipular JSON
if ! command -v jq &> /dev/null; then
    brew install jq
    log_success "jq instalado"
else
    log_success "jq ya instalado"
fi

# VS Code (opcional)
echo ""
read -p "¿Instalar Visual Studio Code? (s/n): " install_vscode
if [[ $install_vscode == "s" || $install_vscode == "S" ]]; then
    if [ -d "/Applications/Visual Studio Code.app" ]; then
        log_success "VS Code ya instalado"
    else
        brew install --cask visual-studio-code
        log_success "VS Code instalado"
    fi
fi

# Azure Data Studio (opcional)
echo ""
read -p "¿Instalar Azure Data Studio? (s/n): " install_ads
if [[ $install_ads == "s" || $install_ads == "S" ]]; then
    if [ -d "/Applications/Azure Data Studio.app" ]; then
        log_success "Azure Data Studio ya instalado"
    else
        brew install --cask azure-data-studio
        log_success "Azure Data Studio instalado"
    fi
fi

# ====================================
# 10. Configurar Azure
# ====================================
echo ""
echo "════════════════════════════════════════════════════════════"
log_info "Configuración de Azure"
echo "════════════════════════════════════════════════════════════"
echo ""

read -p "¿Configurar Azure ahora? (s/n): " configure_azure
if [[ $configure_azure == "s" || $configure_azure == "S" ]]; then
    
    echo ""
    log_info "Iniciando sesión en Azure..."
    az login
    
    echo ""
    log_info "Selecciona tu suscripción de Azure:"
    az account list --output table
    
    echo ""
    read -p "Ingresa el ID de tu suscripción: " subscription_id
    az account set --subscription "$subscription_id"
    
    log_success "Suscripción configurada: $(az account show --query name -o tsv)"
    
    # Crear Service Principal
    echo ""
    read -p "¿Crear Service Principal para Terraform? (s/n): " create_sp
    if [[ $create_sp == "s" || $create_sp == "S" ]]; then
        log_info "Creando Service Principal..."
        
        sp_output=$(az ad sp create-for-rbac \
            --name "sp-terraform-roboadvisor" \
            --role Contributor \
            --scopes "/subscriptions/$subscription_id")
        
        # Extraer valores
        app_id=$(echo $sp_output | jq -r '.appId')
        password=$(echo $sp_output | jq -r '.password')
        tenant=$(echo $sp_output | jq -r '.tenant')
        
        # Guardar en archivo
        cat > ~/.azure_robo_advisor << EOF
# Azure Service Principal para Robo-Advisor
export ARM_CLIENT_ID="$app_id"
export ARM_CLIENT_SECRET="$password"
export ARM_SUBSCRIPTION_ID="$subscription_id"
export ARM_TENANT_ID="$tenant"

# Configuración del proyecto
export PROJECT_NAME="roboadvisor"
export ENVIRONMENT="dev"
export LOCATION="eastus"
EOF
        
        chmod 600 ~/.azure_robo_advisor
        
        log_success "Service Principal creado y guardado en ~/.azure_robo_advisor"
        
        # Agregar a .zshrc si no existe
        if ! grep -q "source ~/.azure_robo_advisor" ~/.zshrc; then
            echo "" >> ~/.zshrc
            echo "# Azure Robo-Advisor Environment Variables" >> ~/.zshrc
            echo "source ~/.azure_robo_advisor" >> ~/.zshrc
            log_success "Variables agregadas a ~/.zshrc"
        fi
        
        # Cargar variables
        source ~/.azure_robo_advisor
        
        echo ""
        log_warning "⚠ IMPORTANTE: Guarda estas credenciales en un lugar seguro:"
        echo "  App ID: $app_id"
        echo "  Password: $password"
        echo "  Tenant: $tenant"
        echo ""
        echo "  Archivo: ~/.azure_robo_advisor"
        
        read -p "Presiona Enter cuando hayas guardado esta información..."
    fi
fi

# ====================================
# 11. Generar Diagramas
# ====================================
echo ""
echo "════════════════════════════════════════════════════════════"
log_info "Generando Diagramas PlantUML"
echo "════════════════════════════════════════════════════════════"

PROJECT_DIR="$HOME/Desktop/gpt/robo-advisor"

if [ -d "$PROJECT_DIR/diagrams" ]; then
    cd "$PROJECT_DIR/diagrams"
    
    log_info "Generando diagramas en PNG..."
    plantuml -tpng *.puml
    
    log_info "Generando diagramas en SVG..."
    plantuml -tsvg *.puml
    
    log_success "Diagramas generados en: $PROJECT_DIR/diagrams"
    
    # Copiar a carpeta de presentación
    if [ -d "$PROJECT_DIR/presentation" ]; then
        mkdir -p "$PROJECT_DIR/presentation/images"
        cp *.png "$PROJECT_DIR/presentation/images/"
        log_success "Diagramas copiados a: $PROJECT_DIR/presentation/images"
    fi
else
    log_warning "Directorio de diagramas no encontrado: $PROJECT_DIR/diagrams"
fi

# ====================================
# 12. Resumen
# ====================================
echo ""
echo "╔════════════════════════════════════════════════════════════╗"
echo "║              ✓ INSTALACIÓN COMPLETADA                     ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo ""

log_success "Todas las herramientas están instaladas"
echo ""

echo "Herramientas instaladas:"
echo "  • Azure CLI:              $(az version --query '\"azure-cli\"' -o tsv)"
echo "  • Terraform:              $(terraform version | head -n1 | cut -d' ' -f2)"
echo "  • Python:                 $(python3.11 --version | cut -d' ' -f2)"
echo "  • Node.js:                $(node --version)"
echo "  • Azure Functions Tools:  $(func --version)"
echo "  • Git:                    $(git --version | cut -d' ' -f3)"
echo "  • PlantUML:               ✓"
echo "  • Graphviz:               ✓"
echo "  • jq:                     $(jq --version)"

echo ""
echo "Próximos pasos:"
echo ""
echo "1. Abrir una nueva terminal para cargar variables de entorno"
echo ""
echo "2. Verificar configuración de Azure:"
echo "   $ source ~/.azure_robo_advisor"
echo "   $ az account show"
echo ""
echo "3. Ver guía completa:"
echo "   $ open $HOME/Desktop/gpt/guia.md"
echo ""
echo "4. Desplegar infraestructura:"
echo "   $ cd $PROJECT_DIR/infrastructure"
echo "   $ terraform init"
echo "   $ terraform plan -var='environment=dev'"
echo "   $ terraform apply -var='environment=dev'"
echo ""
echo "5. Ver diagramas generados:"
echo "   $ open $PROJECT_DIR/diagrams/architecture.png"
echo ""

log_success "Instalación completa. ¡Buena suerte con tu proyecto!"
echo ""
