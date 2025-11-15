"""
Function App: ETL Pipeline
Procesa transacciones del Core Bancario y las carga en Azure Synapse Analytics
"""
import azure.functions as func
import logging
import os
import json
import pandas as pd
from datetime import datetime
from azure.storage.filedatalake import DataLakeServiceClient
from azure.identity import DefaultAzureCredential
from azure.keyvault.secrets import SecretClient
import pyodbc

app = func.FunctionApp()

# Configuración desde variables de entorno
DATALAKE_ACCOUNT_NAME = os.getenv("DATALAKE_ACCOUNT_NAME")
KEY_VAULT_URI = os.getenv("KEY_VAULT_URI")
ENVIRONMENT = os.getenv("ENVIRONMENT", "dev")


def get_datalake_client():
    """Obtiene cliente de Data Lake usando Managed Identity"""
    credential = DefaultAzureCredential()
    account_url = f"https://{DATALAKE_ACCOUNT_NAME}.dfs.core.windows.net"
    return DataLakeServiceClient(account_url=account_url, credential=credential)


def get_secret(secret_name: str) -> str:
    """Obtiene un secreto desde Key Vault"""
    credential = DefaultAzureCredential()
    client = SecretClient(vault_url=KEY_VAULT_URI, credential=credential)
    secret = client.get_secret(secret_name)
    return secret.value


def validate_transaction_schema(data: dict) -> bool:
    """Valida el esquema de una transacción"""
    required_fields = [
        "transaccion_id",
        "cliente_id",
        "cuenta_id",
        "monto",
        "tipo_transaccion",
        "fecha",
    ]
    return all(field in data for field in required_fields)


def categorize_transaction(descripcion: str, monto: float) -> str:
    """
    Categoriza una transacción basándose en la descripción y monto.
    En producción, esto usaría un modelo de ML.
    """
    descripcion_lower = descripcion.lower()

    categorias = {
        "Alimentación": ["restaurant", "supermercado", "grocery", "food"],
        "Transporte": ["uber", "taxi", "gasolina", "parking", "metro"],
        "Entretenimiento": ["netflix", "spotify", "cine", "teatro", "juego"],
        "Salud": ["farmacia", "hospital", "doctor", "clinica", "seguro"],
        "Educación": ["universidad", "curso", "libro", "escuela"],
        "Servicios": ["luz", "agua", "internet", "telefono", "gas"],
        "Compras": ["amazon", "tienda", "mall", "shop"],
    }

    for categoria, keywords in categorias.items():
        if any(keyword in descripcion_lower for keyword in keywords):
            return categoria

    # Categorización por monto (fallback)
    if monto < 50:
        return "Pequeños gastos"
    elif monto < 500:
        return "Gastos medios"
    else:
        return "Grandes compras"


@app.blob_trigger(
    arg_name="myblob",
    path="raw/transactions/{name}",
    connection="DATALAKE_CONNECTION_STRING",
)
def etl_process_transactions(myblob: func.InputStream):
    """
    Trigger: Se ejecuta cuando llega un nuevo archivo al Data Lake (container 'raw')
    Proceso:
    1. Lee el archivo (CSV/JSON)
    2. Valida y limpia los datos
    3. Enriquece con categorías
    4. Carga a Synapse Analytics
    """
    logging.info(
        f"ETL Pipeline triggered. Processing blob: {myblob.name}, Size: {myblob.length} bytes"
    )

    batch_id = f"{ENVIRONMENT}_{datetime.utcnow().strftime('%Y%m%d_%H%M%S')}"

    try:
        # 1. Leer datos
        content = myblob.read().decode("utf-8")

        if myblob.name.endswith(".json"):
            transactions = json.loads(content)
        elif myblob.name.endswith(".csv"):
            df = pd.read_csv(pd.io.common.StringIO(content))
            transactions = df.to_dict("records")
        else:
            raise ValueError(f"Formato de archivo no soportado: {myblob.name}")

        logging.info(f"Loaded {len(transactions)} transactions")

        # 2. Validar y limpiar
        valid_transactions = []
        invalid_count = 0

        for txn in transactions:
            if validate_transaction_schema(txn):
                # Limpieza de datos
                txn["monto"] = float(txn["monto"])
                txn["fecha"] = pd.to_datetime(txn["fecha"]).strftime("%Y-%m-%d %H:%M:%S")
                
                # Enriquecimiento: Categorizar transacción
                txn["categoria_gasto"] = categorize_transaction(
                    txn.get("descripcion", ""), txn["monto"]
                )
                
                txn["etl_batch_id"] = batch_id
                valid_transactions.append(txn)
            else:
                invalid_count += 1
                logging.warning(f"Invalid transaction schema: {txn}")

        logging.info(f"Valid: {len(valid_transactions)}, Invalid: {invalid_count}")

        # 3. Guardar versión procesada en Data Lake
        datalake_client = get_datalake_client()
        file_system_client = datalake_client.get_file_system_client("processed")

        processed_filename = f"transactions_{batch_id}.json"
        file_client = file_system_client.get_file_client(processed_filename)
        
        processed_data = json.dumps(valid_transactions, indent=2)
        file_client.upload_data(processed_data, overwrite=True)

        logging.info(f"Saved processed data to: processed/{processed_filename}")

        # 4. Cargar a Synapse Analytics
        if len(valid_transactions) > 0:
            load_to_synapse(valid_transactions)

        # 5. Métricas de éxito
        return {
            "status": "success",
            "batch_id": batch_id,
            "total_records": len(transactions),
            "valid_records": len(valid_transactions),
            "invalid_records": invalid_count,
            "error_rate": round((invalid_count / len(transactions)) * 100, 2),
        }

    except Exception as e:
        logging.error(f"ETL Pipeline failed: {str(e)}")
        
        # Mover archivo a container de error
        try:
            datalake_client = get_datalake_client()
            # Lógica para mover a /error omitida por brevedad
        except Exception as move_error:
            logging.error(f"Failed to move file to error container: {move_error}")
        
        raise


def load_to_synapse(transactions: list):
    """Carga transacciones a Azure Synapse Analytics"""
    try:
        # Obtener connection string desde Key Vault
        conn_string = get_secret("synapse-connection-string")

        # Conectar a Synapse
        conn = pyodbc.connect(conn_string)
        cursor = conn.cursor()

        # Insert batch (en producción, usar COPY INTO para mejor performance)
        insert_query = """
        INSERT INTO dbo.Fact_Transacciones 
        (transaccion_id, cliente_id, cuenta_id, monto, tipo_transaccion, 
         categoria_gasto, fecha, etl_batch_id, created_at)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, GETDATE())
        """

        for txn in transactions:
            cursor.execute(
                insert_query,
                txn["transaccion_id"],
                txn["cliente_id"],
                txn["cuenta_id"],
                txn["monto"],
                txn["tipo_transaccion"],
                txn["categoria_gasto"],
                txn["fecha"],
                txn["etl_batch_id"],
            )

        conn.commit()
        cursor.close()
        conn.close()

        logging.info(f"Successfully loaded {len(transactions)} transactions to Synapse")

    except Exception as e:
        logging.error(f"Failed to load to Synapse: {str(e)}")
        raise


@app.route(route="health", methods=["GET"], auth_level=func.AuthLevel.ANONYMOUS)
def health_check(req: func.HttpRequest) -> func.HttpResponse:
    """Health check endpoint para monitoreo"""
    return func.HttpResponse(
        json.dumps({"status": "healthy", "environment": ENVIRONMENT, "service": "etl-pipeline"}),
        mimetype="application/json",
        status_code=200,
    )
