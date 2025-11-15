-- ====================================
-- Script SQL: Creación del Data Warehouse
-- Azure Synapse Analytics - Modelo Dimensional
-- Proyecto: Robo-Advisor
-- ====================================

-- ====================================
-- 1. DIMENSIÓN: Dim_Cliente
-- SCD Tipo 2 para mantener historial
-- ====================================
CREATE TABLE dbo.Dim_Cliente (
    cliente_key INT IDENTITY(1,1) NOT NULL,
    cliente_id VARCHAR(20) NOT NULL,
    nombre_completo NVARCHAR(200) NOT NULL,
    fecha_nacimiento DATE,
    edad INT,
    genero NVARCHAR(10),
    segmento NVARCHAR(50),
    perfil_riesgo NVARCHAR(20),
    ingresos_estimados DECIMAL(18,2),
    score_crediticio INT,
    ciudad NVARCHAR(100),
    pais NVARCHAR(50),
    -- Campos SCD Tipo 2
    fecha_inicio DATE NOT NULL DEFAULT GETDATE(),
    fecha_fin DATE,
    es_vigente BIT NOT NULL DEFAULT 1,
    -- Auditoría
    created_at DATETIME2 NOT NULL DEFAULT GETDATE(),
    updated_at DATETIME2 NOT NULL DEFAULT GETDATE(),
    CONSTRAINT PK_Dim_Cliente PRIMARY KEY NONCLUSTERED (cliente_key)
)
WITH (
    DISTRIBUTION = REPLICATE,
    HEAP
);

-- Índice en la clave de negocio
CREATE NONCLUSTERED INDEX IX_Dim_Cliente_ClienteID 
ON dbo.Dim_Cliente(cliente_id, es_vigente);

GO

-- ====================================
-- 2. DIMENSIÓN: Dim_Producto
-- ====================================
CREATE TABLE dbo.Dim_Producto (
    producto_key INT IDENTITY(1,1) NOT NULL,
    producto_id VARCHAR(20) NOT NULL,
    nombre_producto NVARCHAR(100) NOT NULL,
    tipo_producto NVARCHAR(50) NOT NULL,
    categoria NVARCHAR(50),
    tasa_interes DECIMAL(5,2),
    comision DECIMAL(5,2),
    plazo_meses INT,
    monto_minimo DECIMAL(18,2),
    monto_maximo DECIMAL(18,2),
    es_recomendable BIT DEFAULT 1,
    descripcion NVARCHAR(500),
    -- Auditoría
    created_at DATETIME2 NOT NULL DEFAULT GETDATE(),
    updated_at DATETIME2 NOT NULL DEFAULT GETDATE(),
    CONSTRAINT PK_Dim_Producto PRIMARY KEY NONCLUSTERED (producto_key)
)
WITH (
    DISTRIBUTION = REPLICATE,
    HEAP
);

CREATE NONCLUSTERED INDEX IX_Dim_Producto_ProductoID 
ON dbo.Dim_Producto(producto_id);

GO

-- ====================================
-- 3. DIMENSIÓN: Dim_Tiempo
-- ====================================
CREATE TABLE dbo.Dim_Tiempo (
    tiempo_key INT NOT NULL,
    fecha DATE NOT NULL,
    anio INT NOT NULL,
    mes INT NOT NULL,
    dia INT NOT NULL,
    trimestre INT NOT NULL,
    semana INT NOT NULL,
    dia_semana NVARCHAR(20) NOT NULL,
    nombre_mes NVARCHAR(20) NOT NULL,
    es_fin_semana BIT NOT NULL,
    es_festivo BIT NOT NULL DEFAULT 0,
    CONSTRAINT PK_Dim_Tiempo PRIMARY KEY NONCLUSTERED (tiempo_key)
)
WITH (
    DISTRIBUTION = REPLICATE,
    HEAP
);

CREATE NONCLUSTERED INDEX IX_Dim_Tiempo_Fecha 
ON dbo.Dim_Tiempo(fecha);

GO

-- ====================================
-- 4. DIMENSIÓN: Dim_Cuenta
-- ====================================
CREATE TABLE dbo.Dim_Cuenta (
    cuenta_key INT IDENTITY(1,1) NOT NULL,
    cuenta_id VARCHAR(30) NOT NULL,
    tipo_cuenta NVARCHAR(50) NOT NULL,
    moneda VARCHAR(3) NOT NULL DEFAULT 'USD',
    saldo_actual DECIMAL(18,2),
    fecha_apertura DATE,
    estado NVARCHAR(20) NOT NULL DEFAULT 'ACTIVA',
    -- Auditoría
    created_at DATETIME2 NOT NULL DEFAULT GETDATE(),
    updated_at DATETIME2 NOT NULL DEFAULT GETDATE(),
    CONSTRAINT PK_Dim_Cuenta PRIMARY KEY NONCLUSTERED (cuenta_key)
)
WITH (
    DISTRIBUTION = REPLICATE,
    HEAP
);

CREATE NONCLUSTERED INDEX IX_Dim_Cuenta_CuentaID 
ON dbo.Dim_Cuenta(cuenta_id);

GO

-- ====================================
-- 5. TABLA DE HECHOS: Fact_Transacciones
-- ====================================
CREATE TABLE dbo.Fact_Transacciones (
    transaccion_id BIGINT NOT NULL,
    cliente_key INT NOT NULL,
    producto_key INT,
    tiempo_key INT NOT NULL,
    cuenta_key INT NOT NULL,
    -- Métricas
    monto DECIMAL(18,2) NOT NULL,
    saldo_posterior DECIMAL(18,2),
    -- Dimensiones degeneradas
    categoria_gasto NVARCHAR(50),
    tipo_transaccion NVARCHAR(20) NOT NULL,
    canal NVARCHAR(20),
    descripcion NVARCHAR(200),
    -- Auditoría y linaje
    etl_batch_id VARCHAR(50),
    created_at DATETIME2 NOT NULL DEFAULT GETDATE(),
    CONSTRAINT PK_Fact_Transacciones PRIMARY KEY NONCLUSTERED (transaccion_id)
)
WITH (
    DISTRIBUTION = HASH(cliente_key),
    CLUSTERED COLUMNSTORE INDEX
);

-- Índices adicionales para mejorar queries
CREATE NONCLUSTERED INDEX IX_Fact_Transacciones_ClienteTiempo 
ON dbo.Fact_Transacciones(cliente_key, tiempo_key);

CREATE NONCLUSTERED INDEX IX_Fact_Transacciones_Categoria 
ON dbo.Fact_Transacciones(categoria_gasto);

GO

-- ====================================
-- 6. POBLAR DIMENSIÓN TIEMPO
-- Genera fechas para 5 años (2023-2028)
-- ====================================
DECLARE @StartDate DATE = '2023-01-01';
DECLARE @EndDate DATE = '2028-12-31';

WHILE @StartDate <= @EndDate
BEGIN
    INSERT INTO dbo.Dim_Tiempo (
        tiempo_key, fecha, anio, mes, dia, trimestre, semana, 
        dia_semana, nombre_mes, es_fin_semana, es_festivo
    )
    VALUES (
        CAST(FORMAT(@StartDate, 'yyyyMMdd') AS INT),
        @StartDate,
        YEAR(@StartDate),
        MONTH(@StartDate),
        DAY(@StartDate),
        DATEPART(QUARTER, @StartDate),
        DATEPART(WEEK, @StartDate),
        DATENAME(WEEKDAY, @StartDate),
        DATENAME(MONTH, @StartDate),
        CASE WHEN DATEPART(WEEKDAY, @StartDate) IN (1, 7) THEN 1 ELSE 0 END,
        0  -- Festivos se actualizan manualmente
    );
    
    SET @StartDate = DATEADD(DAY, 1, @StartDate);
END;

GO

-- ====================================
-- 7. DATOS DE EJEMPLO: Dim_Producto
-- ====================================
INSERT INTO dbo.Dim_Producto (producto_id, nombre_producto, tipo_producto, categoria, tasa_interes, comision, plazo_meses, monto_minimo, monto_maximo, es_recomendable, descripcion)
VALUES 
    ('INV001', 'Fondo de Inversión en Renta Variable', 'Inversión', 'Renta Variable', 12.50, 0.50, NULL, 5000, 1000000, 1, 'Portafolio diversificado con acciones de alto crecimiento'),
    ('INV002', 'Fondo Mixto Balanceado', 'Inversión', 'Mixto', 9.00, 0.40, NULL, 3000, 500000, 1, 'Balance entre renta fija (60%) y variable (40%)'),
    ('INV003', 'Depósito a Plazo Fijo Premium', 'Inversión', 'Renta Fija', 5.50, 0.00, 12, 10000, 500000, 1, 'Inversión segura con tasa garantizada a 12 meses'),
    ('SEG001', 'Seguro de Vida con Inversión', 'Protección', 'Seguros', NULL, 2.00, NULL, 100, 50000, 1, 'Protección familiar con componente de inversión'),
    ('CRE001', 'Línea de Crédito Personal', 'Crédito', 'Crédito Personal', 8.90, 1.50, 48, 5000, 100000, 1, 'Crédito pre-aprobado con tasa preferencial'),
    ('CRE002', 'Tarjeta de Crédito Gold', 'Crédito', 'Tarjeta', 24.90, 0.00, NULL, 0, 50000, 1, 'Tarjeta con cashback y beneficios premium');

GO

-- ====================================
-- 8. DATOS DE EJEMPLO: Dim_Cliente
-- ====================================
INSERT INTO dbo.Dim_Cliente (cliente_id, nombre_completo, fecha_nacimiento, edad, genero, segmento, perfil_riesgo, ingresos_estimados, score_crediticio, ciudad, pais)
VALUES 
    ('CLI001', 'Juan Pérez García', '1985-03-15', 38, 'M', 'Premium', 'Moderado', 85000, 750, 'Ciudad de México', 'México'),
    ('CLI002', 'María Rodríguez López', '1990-07-22', 33, 'F', 'Plus', 'Agresivo', 120000, 780, 'Monterrey', 'México'),
    ('CLI003', 'Carlos Sánchez Morales', '1978-11-10', 45, 'M', 'Gold', 'Conservador', 150000, 720, 'Guadalajara', 'México'),
    ('CLI004', 'Ana Martínez Hernández', '1995-02-28', 28, 'F', 'Básico', 'Moderado', 45000, 680, 'Puebla', 'México'),
    ('CLI005', 'Roberto González Torres', '1982-09-05', 41, 'M', 'Premium', 'Agresivo', 95000, 760, 'Querétaro', 'México');

GO

-- ====================================
-- 9. VISTA: Análisis de Transacciones por Cliente
-- ====================================
CREATE VIEW dbo.vw_Analisis_Cliente_Transacciones
AS
SELECT 
    c.cliente_id,
    c.nombre_completo,
    c.segmento,
    c.perfil_riesgo,
    c.ingresos_estimados,
    t.anio,
    t.mes,
    t.nombre_mes,
    COUNT(DISTINCT ft.transaccion_id) as total_transacciones,
    SUM(CASE WHEN ft.tipo_transaccion = 'debito' THEN ft.monto ELSE 0 END) as total_gastos,
    SUM(CASE WHEN ft.tipo_transaccion = 'credito' THEN ft.monto ELSE 0 END) as total_ingresos,
    AVG(CASE WHEN ft.tipo_transaccion = 'debito' THEN ft.monto END) as gasto_promedio
FROM dbo.Fact_Transacciones ft
INNER JOIN dbo.Dim_Cliente c ON ft.cliente_key = c.cliente_key
INNER JOIN dbo.Dim_Tiempo t ON ft.tiempo_key = t.tiempo_key
WHERE c.es_vigente = 1
GROUP BY 
    c.cliente_id, c.nombre_completo, c.segmento, c.perfil_riesgo, 
    c.ingresos_estimados, t.anio, t.mes, t.nombre_mes;

GO

-- ====================================
-- 10. STORED PROCEDURE: Actualizar SCD Tipo 2
-- ====================================
CREATE PROCEDURE dbo.sp_Update_Cliente_SCD2
    @cliente_id VARCHAR(20),
    @nuevo_segmento NVARCHAR(50),
    @nuevo_perfil_riesgo NVARCHAR(20),
    @nuevos_ingresos DECIMAL(18,2)
AS
BEGIN
    SET NOCOUNT ON;
    
    -- Cerrar registro actual
    UPDATE dbo.Dim_Cliente
    SET fecha_fin = GETDATE(),
        es_vigente = 0,
        updated_at = GETDATE()
    WHERE cliente_id = @cliente_id
        AND es_vigente = 1;
    
    -- Insertar nuevo registro
    INSERT INTO dbo.Dim_Cliente (
        cliente_id, nombre_completo, fecha_nacimiento, edad, genero,
        segmento, perfil_riesgo, ingresos_estimados, score_crediticio,
        ciudad, pais, fecha_inicio, es_vigente
    )
    SELECT 
        cliente_id, nombre_completo, fecha_nacimiento, edad, genero,
        @nuevo_segmento, @nuevo_perfil_riesgo, @nuevos_ingresos, score_crediticio,
        ciudad, pais, GETDATE(), 1
    FROM dbo.Dim_Cliente
    WHERE cliente_id = @cliente_id
        AND es_vigente = 0
        AND fecha_fin = (
            SELECT MAX(fecha_fin) 
            FROM dbo.Dim_Cliente 
            WHERE cliente_id = @cliente_id
        );
END;

GO

-- ====================================
-- 11. CONSULTAS ANALÍTICAS CON ROLLUP Y CUBE
-- ====================================

-- Ejemplo 1: Total de transacciones por año, mes y categoría (ROLLUP)
-- ROLLUP crea subtotales jerárquicos
SELECT 
    t.anio,
    t.mes,
    ft.categoria_gasto,
    COUNT(*) as num_transacciones,
    SUM(ft.monto) as monto_total
FROM dbo.Fact_Transacciones ft
INNER JOIN dbo.Dim_Tiempo t ON ft.tiempo_key = t.tiempo_key
WHERE t.anio = 2024
GROUP BY ROLLUP(t.anio, t.mes, ft.categoria_gasto)
ORDER BY t.anio, t.mes, ft.categoria_gasto;

GO

-- Ejemplo 2: Análisis multidimensional con CUBE
-- CUBE crea todas las combinaciones posibles de agregación
SELECT 
    c.segmento,
    c.perfil_riesgo,
    t.trimestre,
    COUNT(DISTINCT ft.transaccion_id) as transacciones,
    SUM(ft.monto) as volumen_total,
    AVG(ft.monto) as monto_promedio
FROM dbo.Fact_Transacciones ft
INNER JOIN dbo.Dim_Cliente c ON ft.cliente_key = c.cliente_key
INNER JOIN dbo.Dim_Tiempo t ON ft.tiempo_key = t.tiempo_key
WHERE c.es_vigente = 1
    AND t.anio = 2024
GROUP BY CUBE(c.segmento, c.perfil_riesgo, t.trimestre)
ORDER BY c.segmento, c.perfil_riesgo, t.trimestre;

GO

-- ====================================
-- FIN DEL SCRIPT
-- ====================================
