/* =========================================================
   Row-Level Security por sucursal - BancoAndino
   El aislamiento lo aplica el motor con una security policy:
   el FILTER recorta las filas que cada principal puede leer y
   el BLOCK rechaza el INSERT en una sucursal ajena. La
   aplicacion no agrega ningun WHERE por sucursal.

   - cajero_ana        -> sucursal 1 (La Paz)
   - supervisor_luis   -> sucursal 2 (Santa Cruz)
   - riesgos / auditor -> sin mapeo: ven todas (riesgo global
                          y auditoria, por diseno)
   - dba_admin         -> sin SELECT sobre la tabla; ve la
                          politica pero no las filas

   Tabla nueva y no una columna en dbo.Clientes: 01_esquema
   recrea Clientes y las demos existentes siguen igual.
   Idempotente: se puede reejecutar.
   ========================================================= */
USE BancoAndino;
GO

-- ---------- tablas de apoyo ----------
IF OBJECT_ID('dbo.Sucursales') IS NULL
BEGIN
    CREATE TABLE dbo.Sucursales (
        SucursalID INT PRIMARY KEY,
        Nombre     NVARCHAR(60) NOT NULL
    );
END
GO

IF OBJECT_ID('dbo.SucursalUsuario') IS NULL
BEGIN
    -- Usuario de base -> sucursal que tiene asignada.
    -- Sin fila significa "sin restriccion" (riesgos, auditor).
    CREATE TABLE dbo.SucursalUsuario (
        UsuarioBase SYSNAME PRIMARY KEY,
        SucursalID  INT NULL REFERENCES dbo.Sucursales(SucursalID)
    );
END
GO

IF OBJECT_ID('dbo.MovimientosSucursal') IS NULL
BEGIN
    CREATE TABLE dbo.MovimientosSucursal (
        MovimientoID INT PRIMARY KEY IDENTITY,
        SucursalID   INT NOT NULL REFERENCES dbo.Sucursales(SucursalID),
        -- Sin FK a Clientes: 01_esquema elimina y recrea esa tabla.
        ClienteID    INT NOT NULL,
        Tipo         NVARCHAR(20)  NOT NULL,
        Monto        DECIMAL(12,2) NOT NULL,
        Fecha        DATETIME2     NOT NULL DEFAULT SYSDATETIME(),
        Detalle      NVARCHAR(120) NULL
    );
END
GO

-- ---------- datos de ejemplo ----------
MERGE dbo.Sucursales AS d
USING (VALUES (1, N'La Paz'), (2, N'Santa Cruz'), (3, N'Cochabamba')) AS s (SucursalID, Nombre)
ON d.SucursalID = s.SucursalID
WHEN MATCHED THEN UPDATE SET Nombre = s.Nombre
WHEN NOT MATCHED THEN INSERT (SucursalID, Nombre) VALUES (s.SucursalID, s.Nombre);
GO

MERGE dbo.SucursalUsuario AS d
USING (VALUES ('cajero_ana', 1), ('supervisor_luis', 2)) AS s (UsuarioBase, SucursalID)
ON d.UsuarioBase = s.UsuarioBase
WHEN MATCHED THEN UPDATE SET SucursalID = s.SucursalID
WHEN NOT MATCHED THEN INSERT (UsuarioBase, SucursalID) VALUES (s.UsuarioBase, s.SucursalID);
GO

IF NOT EXISTS (SELECT 1 FROM dbo.MovimientosSucursal)
BEGIN
    INSERT INTO dbo.MovimientosSucursal (SucursalID, ClienteID, Tipo, Monto, Detalle) VALUES
     (1, 1, N'Deposito',      1500.00, N'Caja La Paz'),
     (1, 2, N'Retiro',         300.00, N'Ventanilla 2'),
     (1, 5, N'Transferencia',  700.00, N'A otra cuenta'),
     (2, 3, N'Deposito',      2200.00, N'Caja Santa Cruz'),
     (2, 4, N'Retiro',         150.00, N'Cajero automatico'),
     (2, 5, N'Pago',            90.00, N'Servicio'),
     (3, 1, N'Deposito',      5000.00, N'Caja Cochabamba'),
     (3, 3, N'Retiro',         250.00, N'Ventanilla 1'),
     (3, 4, N'Pago',           640.00, N'Servicio');
END
GO

-- ---------- funcion predicado ----------
-- Se rehace la politica antes de tocar la funcion: una funcion con
-- SCHEMABINDING que usa una policy no se puede alterar mientras exista.
IF EXISTS (SELECT 1 FROM sys.security_policies WHERE object_id = OBJECT_ID('dbo.PoliticaSucursal'))
    DROP SECURITY POLICY dbo.PoliticaSucursal;
GO

CREATE OR ALTER FUNCTION dbo.fn_SucursalVisible (@SucursalID INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS visible
    WHERE NOT EXISTS (SELECT 1 FROM dbo.SucursalUsuario WHERE UsuarioBase = USER_NAME())
       OR @SucursalID = (SELECT SucursalID FROM dbo.SucursalUsuario WHERE UsuarioBase = USER_NAME());
GO

CREATE SECURITY POLICY dbo.PoliticaSucursal
    ADD FILTER PREDICATE dbo.fn_SucursalVisible(SucursalID) ON dbo.MovimientosSucursal,
    ADD BLOCK  PREDICATE dbo.fn_SucursalVisible(SucursalID) ON dbo.MovimientosSucursal AFTER INSERT
WITH (STATE = ON);
GO

-- ---------- permisos por rol ----------
-- La tabla de mapeo no es sensible (usuario -> sucursal) y la necesita
-- el predicado; Sucursales da el nombre para la consola.
GRANT SELECT ON dbo.Sucursales TO rol_cajero, rol_supervisor, rol_riesgos, rol_auditor;
GRANT SELECT ON dbo.SucursalUsuario TO rol_cajero, rol_supervisor, rol_riesgos, rol_auditor;
GRANT SELECT ON dbo.MovimientosSucursal TO rol_cajero, rol_supervisor, rol_riesgos, rol_auditor;
GO

-- Solo el cajero da de alta; el BLOCK decide en que sucursal.
GRANT INSERT ON dbo.MovimientosSucursal TO rol_cajero;
GO

-- La aplicacion lee el mapeo y el catalogo para la pantalla; las filas
-- las consulta suplantando al principal de la sesion.
GRANT SELECT ON dbo.Sucursales TO app_bancoandino;
GRANT SELECT ON dbo.SucursalUsuario TO app_bancoandino;
GO

-- ---------- comprobacion en el contexto real ----------
EXECUTE AS USER = 'cajero_ana';
SELECT USER_NAME() AS principal,
       (SELECT COUNT(*) FROM dbo.MovimientosSucursal)                  AS filas_visibles,
       (SELECT COUNT(DISTINCT SucursalID) FROM dbo.MovimientosSucursal) AS sucursales_visibles,
       HAS_PERMS_BY_NAME('dbo.MovimientosSucursal', 'OBJECT', 'INSERT') AS puede_insertar;
REVERT;
GO

EXECUTE AS USER = 'supervisor_luis';
SELECT USER_NAME() AS principal,
       (SELECT COUNT(*) FROM dbo.MovimientosSucursal)                  AS filas_visibles,
       (SELECT COUNT(DISTINCT SucursalID) FROM dbo.MovimientosSucursal) AS sucursales_visibles,
       HAS_PERMS_BY_NAME('dbo.MovimientosSucursal', 'OBJECT', 'INSERT') AS puede_insertar;
REVERT;
GO

EXECUTE AS USER = 'riesgos_maria';
SELECT USER_NAME() AS principal,
       (SELECT COUNT(*) FROM dbo.MovimientosSucursal)                  AS filas_visibles,
       (SELECT COUNT(DISTINCT SucursalID) FROM dbo.MovimientosSucursal) AS sucursales_visibles;
REVERT;
GO

SELECT p.name AS politica, p.is_enabled AS activa,
       pr.predicate_type_desc AS predicado,
       OBJECT_NAME(pr.target_object_id) AS tabla
FROM sys.security_policies p
JOIN sys.security_predicates pr ON pr.object_id = p.object_id
WHERE p.name = 'PoliticaSucursal'
ORDER BY pr.predicate_type_desc;
GO
