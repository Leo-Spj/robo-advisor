"""
Function App: Robo-Advisor
Motor de recomendaciones financieras personalizadas basado en IA
"""
import azure.functions as func
import logging
import os
import json
from datetime import datetime, timedelta
from typing import Dict, List
from azure.identity import DefaultAzureCredential
from azure.keyvault.secrets import SecretClient
import pyodbc
import numpy as np

app = func.FunctionApp()

# Configuración
KEY_VAULT_URI = os.getenv("KEY_VAULT_URI")
ENVIRONMENT = os.getenv("ENVIRONMENT", "dev")


def get_secret(secret_name: str) -> str:
    """Obtiene secreto desde Key Vault"""
    credential = DefaultAzureCredential()
    client = SecretClient(vault_url=KEY_VAULT_URI, credential=credential)
    return client.get_secret(secret_name).value


def get_synapse_connection():
    """Establece conexión con Synapse Analytics"""
    conn_string = get_secret("synapse-connection-string")
    return pyodbc.connect(conn_string)


def get_customer_profile(user_id: str) -> Dict:
    """
    Obtiene el perfil del cliente desde Synapse Analytics
    Incluye: edad, ingresos, segmento, perfil de riesgo, comportamiento transaccional
    """
    conn = get_synapse_connection()
    cursor = conn.cursor()

    query = """
    SELECT 
        c.cliente_id,
        c.nombre_completo,
        c.edad,
        c.segmento,
        c.perfil_riesgo,
        c.ingresos_estimados,
        c.score_crediticio,
        COUNT(DISTINCT t.transaccion_id) as total_transacciones,
        SUM(CASE WHEN t.tipo_transaccion = 'debito' THEN t.monto ELSE 0 END) as gastos_totales,
        SUM(CASE WHEN t.tipo_transaccion = 'credito' THEN t.monto ELSE 0 END) as ingresos_totales
    FROM dbo.Dim_Cliente c
    LEFT JOIN dbo.Fact_Transacciones t ON c.cliente_id = t.cliente_id
    WHERE c.cliente_id = ? 
        AND c.es_vigente = 1
        AND t.fecha >= DATEADD(month, -6, GETDATE())
    GROUP BY 
        c.cliente_id, c.nombre_completo, c.edad, c.segmento, 
        c.perfil_riesgo, c.ingresos_estimados, c.score_crediticio
    """

    cursor.execute(query, user_id)
    row = cursor.fetchone()

    if not row:
        cursor.close()
        conn.close()
        return None

    profile = {
        "cliente_id": row[0],
        "nombre": row[1],
        "edad": row[2],
        "segmento": row[3],
        "perfil_riesgo": row[4],
        "ingresos_estimados": float(row[5] or 0),
        "score_crediticio": row[6],
        "total_transacciones": row[7],
        "gastos_totales": float(row[8] or 0),
        "ingresos_totales": float(row[9] or 0),
    }

    cursor.close()
    conn.close()
    return profile


def get_spending_by_category(user_id: str) -> Dict[str, float]:
    """Obtiene gastos del cliente agrupados por categoría (últimos 6 meses)"""
    conn = get_synapse_connection()
    cursor = conn.cursor()

    query = """
    SELECT 
        t.categoria_gasto,
        SUM(t.monto) as total_categoria,
        COUNT(*) as num_transacciones,
        AVG(t.monto) as monto_promedio
    FROM dbo.Fact_Transacciones t
    WHERE t.cliente_id = ?
        AND t.tipo_transaccion = 'debito'
        AND t.fecha >= DATEADD(month, -6, GETDATE())
    GROUP BY t.categoria_gasto
    ORDER BY total_categoria DESC
    """

    cursor.execute(query, user_id)
    rows = cursor.fetchall()

    spending = {}
    for row in rows:
        spending[row[0]] = {
            "total": float(row[1]),
            "transacciones": row[2],
            "promedio": float(row[3]),
        }

    cursor.close()
    conn.close()
    return spending


def calculate_savings_capacity(profile: Dict, spending: Dict) -> float:
    """
    Calcula la capacidad de ahorro del cliente
    Fórmula: (Ingresos - Gastos) / Ingresos
    """
    monthly_income = profile["ingresos_estimados"] / 12
    total_spending = sum(cat["total"] for cat in spending.values())
    monthly_spending = total_spending / 6  # Promedio de 6 meses

    if monthly_income > 0:
        savings_rate = (monthly_income - monthly_spending) / monthly_income
        return max(0, min(1, savings_rate))  # Entre 0 y 1
    return 0


def calculate_risk_score(profile: Dict) -> str:
    """
    Calcula el score de riesgo del cliente basado en múltiples factores
    Retorna: 'conservador', 'moderado', 'agresivo'
    """
    # Si ya tiene perfil de riesgo definido, usarlo
    if profile["perfil_riesgo"]:
        return profile["perfil_riesgo"].lower()

    # Cálculo basado en edad y score crediticio
    edad = profile["edad"]
    score = profile["score_crediticio"] or 600

    if edad < 30 and score > 700:
        return "agresivo"
    elif edad > 50 or score < 650:
        return "conservador"
    else:
        return "moderado"


def generate_recommendations(
    profile: Dict, spending: Dict, savings_capacity: float, risk_profile: str
) -> List[Dict]:
    """
    Genera recomendaciones financieras personalizadas usando lógica de negocio
    En producción, esto usaría un modelo de ML entrenado
    """
    recommendations = []

    # 1. Recomendación de producto de inversión
    if savings_capacity > 0.2:  # Ahorra más del 20%
        if risk_profile == "agresivo":
            recommendations.append(
                {
                    "tipo": "inversion",
                    "producto": "Fondo de Inversión en Renta Variable",
                    "descripcion": "Portafolio diversificado con acciones de alto crecimiento",
                    "rentabilidad_esperada": "12-15% anual",
                    "monto_sugerido": profile["ingresos_estimados"] * 0.15,
                    "prioridad": "alta",
                    "razon": f"Tu capacidad de ahorro es del {savings_capacity*100:.1f}% y tu perfil de riesgo permite inversiones más agresivas.",
                }
            )
        elif risk_profile == "moderado":
            recommendations.append(
                {
                    "tipo": "inversion",
                    "producto": "Fondo Mixto (60% Renta Fija, 40% Variable)",
                    "descripcion": "Balance entre seguridad y crecimiento",
                    "rentabilidad_esperada": "8-10% anual",
                    "monto_sugerido": profile["ingresos_estimados"] * 0.12,
                    "prioridad": "alta",
                    "razon": f"Tu capacidad de ahorro es del {savings_capacity*100:.1f}% y tu perfil equilibrado se beneficia de diversificación.",
                }
            )
        else:  # conservador
            recommendations.append(
                {
                    "tipo": "inversion",
                    "producto": "Depósito a Plazo Fijo Premium",
                    "descripcion": "Inversión segura con tasa de interés garantizada",
                    "rentabilidad_esperada": "5-6% anual",
                    "monto_sugerido": profile["ingresos_estimados"] * 0.10,
                    "prioridad": "media",
                    "razon": f"Tu perfil conservador se beneficia de productos de bajo riesgo con retornos estables.",
                }
            )

    # 2. Recomendación de optimización de gastos
    top_category = max(spending.items(), key=lambda x: x[1]["total"])[0] if spending else None
    if top_category and savings_capacity < 0.15:  # Ahorra menos del 15%
        recommendations.append(
            {
                "tipo": "optimizacion",
                "categoria": top_category,
                "descripcion": f"Tus gastos en {top_category} son altos",
                "monto_actual": spending[top_category]["total"],
                "monto_sugerido": spending[top_category]["total"] * 0.85,
                "ahorro_potencial": spending[top_category]["total"] * 0.15,
                "prioridad": "alta",
                "razon": f"{top_category} representa tu mayor gasto. Reducir un 15% aumentaría tu capacidad de ahorro.",
            }
        )

    # 3. Recomendación de protección (seguro)
    if profile["edad"] > 30 and profile["ingresos_estimados"] > 30000:
        recommendations.append(
            {
                "tipo": "proteccion",
                "producto": "Seguro de Vida con Inversión",
                "descripcion": "Protege a tu familia y genera rendimientos",
                "prima_mensual": profile["ingresos_estimados"] * 0.02 / 12,
                "cobertura": profile["ingresos_estimados"] * 10,
                "prioridad": "media",
                "razon": "A tu edad e ingresos, es importante proteger el patrimonio familiar.",
            }
        )

    # 4. Recomendación de crédito (si aplica)
    if profile["score_crediticio"] and profile["score_crediticio"] > 700:
        if savings_capacity < 0.1:  # Bajo ahorro pero buen score
            recommendations.append(
                {
                    "tipo": "credito",
                    "producto": "Línea de Crédito Personal Pre-aprobada",
                    "descripcion": "Crédito disponible para emergencias con tasa preferencial",
                    "monto_aprobado": profile["ingresos_estimados"] * 2,
                    "tasa_interes": "8.9% anual",
                    "prioridad": "baja",
                    "razon": f"Tu excelente score crediticio ({profile['score_crediticio']}) te califica para tasas preferenciales.",
                }
            )

    return recommendations


@app.route(
    route="recommendations/{user_id}",
    methods=["GET"],
    auth_level=func.AuthLevel.FUNCTION,
)
def get_recommendations(req: func.HttpRequest) -> func.HttpResponse:
    """
    Endpoint principal: GET /api/recommendations/{user_id}
    Retorna recomendaciones financieras personalizadas para un cliente
    """
    user_id = req.route_params.get("user_id")

    logging.info(f"Generating recommendations for user: {user_id}")

    try:
        # 1. Obtener perfil del cliente
        profile = get_customer_profile(user_id)

        if not profile:
            return func.HttpResponse(
                json.dumps(
                    {
                        "error": "Cliente no encontrado",
                        "user_id": user_id,
                    }
                ),
                mimetype="application/json",
                status_code=404,
            )

        # 2. Analizar patrones de gasto
        spending = get_spending_by_category(user_id)

        # 3. Calcular métricas clave
        savings_capacity = calculate_savings_capacity(profile, spending)
        risk_profile = calculate_risk_score(profile)

        # 4. Generar recomendaciones
        recommendations = generate_recommendations(
            profile, spending, savings_capacity, risk_profile
        )

        # 5. Construir respuesta
        response = {
            "user_id": user_id,
            "nombre": profile["nombre"],
            "timestamp": datetime.utcnow().isoformat(),
            "perfil": {
                "edad": profile["edad"],
                "segmento": profile["segmento"],
                "perfil_riesgo": risk_profile,
                "score_crediticio": profile["score_crediticio"],
            },
            "analisis": {
                "capacidad_ahorro": f"{savings_capacity*100:.1f}%",
                "gastos_mensuales_promedio": sum(
                    cat["total"] for cat in spending.values()
                )
                / 6,
                "categorias_principales": list(spending.keys())[:3],
            },
            "recomendaciones": recommendations,
            "metadata": {
                "total_recomendaciones": len(recommendations),
                "periodo_analisis": "últimos 6 meses",
                "proximo_analisis": (datetime.utcnow() + timedelta(days=30)).date().isoformat(),
            },
        }

        logging.info(
            f"Successfully generated {len(recommendations)} recommendations for user {user_id}"
        )

        return func.HttpResponse(
            json.dumps(response, ensure_ascii=False, indent=2),
            mimetype="application/json",
            status_code=200,
        )

    except Exception as e:
        logging.error(f"Error generating recommendations: {str(e)}")
        return func.HttpResponse(
            json.dumps({"error": "Error interno del servidor", "details": str(e)}),
            mimetype="application/json",
            status_code=500,
        )


@app.route(
    route="profile/analyze",
    methods=["POST"],
    auth_level=func.AuthLevel.FUNCTION,
)
def analyze_profile(req: func.HttpRequest) -> func.HttpResponse:
    """
    Endpoint: POST /api/profile/analyze
    Analiza el perfil de riesgo de un cliente basándose en datos proporcionados
    """
    try:
        req_body = req.get_json()
        user_id = req_body.get("user_id")

        if not user_id:
            return func.HttpResponse(
                json.dumps({"error": "user_id es requerido"}),
                mimetype="application/json",
                status_code=400,
            )

        profile = get_customer_profile(user_id)

        if not profile:
            return func.HttpResponse(
                json.dumps({"error": "Cliente no encontrado"}),
                mimetype="application/json",
                status_code=404,
            )

        risk_score = calculate_risk_score(profile)
        spending = get_spending_by_category(user_id)
        savings_capacity = calculate_savings_capacity(profile, spending)

        analysis = {
            "user_id": user_id,
            "perfil_riesgo": risk_score,
            "capacidad_ahorro": savings_capacity,
            "recomendacion_inversion": "alto" if savings_capacity > 0.2 else "medio" if savings_capacity > 0.1 else "bajo",
            "timestamp": datetime.utcnow().isoformat(),
        }

        return func.HttpResponse(
            json.dumps(analysis, indent=2),
            mimetype="application/json",
            status_code=200,
        )

    except Exception as e:
        logging.error(f"Error analyzing profile: {str(e)}")
        return func.HttpResponse(
            json.dumps({"error": str(e)}),
            mimetype="application/json",
            status_code=500,
        )


@app.route(route="health", methods=["GET"], auth_level=func.AuthLevel.ANONYMOUS)
def health_check(req: func.HttpRequest) -> func.HttpResponse:
    """Health check endpoint"""
    return func.HttpResponse(
        json.dumps(
            {
                "status": "healthy",
                "environment": ENVIRONMENT,
                "service": "robo-advisor",
                "timestamp": datetime.utcnow().isoformat(),
            }
        ),
        mimetype="application/json",
        status_code=200,
    )
