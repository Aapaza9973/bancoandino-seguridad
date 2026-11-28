/* =========================================================
   Catálogos de la consola - BancoAndino
   Todo lo que la consola mostraba escrito en el HTML, en app.js
   o en Program.cs vive ahora acá: tipos de transacción, tablas
   de negocio, columnas enmascarables, permisos, acciones,
   funciones de máscara, el ejemplo que firma /api/firma/xmldsig
   y los formularios de alta. La aplicación solo lee estas
   tablas: no queda ningún cliente, empleado ni tipo de
   operación fijo en el frontend ni en el servidor.

   La nómina de prueba no se guarda acá: se lee de
   dbo.UsuariosApp (usuario y rol), que solo tiene el hash
   PBKDF2. Ninguna tabla de catálogo almacena claves.

   Idempotente: se puede reejecutar sin duplicar filas.
   En Windows, ejecutar con:  sqlcmd -f 65001 -i 20_catalogos.sql
   (sin -f 65001, sqlcmd lee el archivo en la página de códigos de la
   consola y "Teléfono" queda guardado como "TelÃ©fono").
   ========================================================= */
USE BancoAndino;
GO

-- La versión anterior de este script guardaba la nómina con sus claves en
-- texto plano. Se elimina: la nómina se lee de dbo.UsuariosApp, que solo
-- guarda el hash PBKDF2, y la consola no muestra claves.
IF OBJECT_ID('dbo.UsuariosDemo') IS NOT NULL
    DROP TABLE dbo.UsuariosDemo;
GO

IF OBJECT_ID('dbo.TiposTransaccion') IS NULL
    CREATE TABLE dbo.TiposTransaccion
    (
        TipoID int           NOT NULL IDENTITY(1, 1) CONSTRAINT PK_TiposTransaccion PRIMARY KEY,
        Nombre nvarchar(40)  NOT NULL CONSTRAINT UQ_TiposTransaccion UNIQUE,
        Orden  int           NOT NULL CONSTRAINT DF_TiposTransaccion_Orden DEFAULT (0)
    );
GO

IF OBJECT_ID('dbo.TablasNegocio') IS NULL
    CREATE TABLE dbo.TablasNegocio
    (
        Tabla   varchar(30) NOT NULL CONSTRAINT PK_TablasNegocio PRIMARY KEY,
        TablaBD varchar(60) NOT NULL,
        Orden   int         NOT NULL CONSTRAINT DF_TablasNegocio_Orden DEFAULT (0)
    );
GO

-- Tabla es el nombre que recibe usp_AdminMascara (Clientes, Empleados), que es
-- el mismo que muestra la vista de administración.
IF OBJECT_ID('dbo.ColumnasMascara') IS NULL
    CREATE TABLE dbo.ColumnasMascara
    (
        Tabla   varchar(30) NOT NULL,
        Columna varchar(60) NOT NULL,
        Orden   int         NOT NULL CONSTRAINT DF_ColumnasMascara_Orden DEFAULT (0),
        CONSTRAINT PK_ColumnasMascara PRIMARY KEY (Tabla, Columna)
    );
GO

IF OBJECT_ID('dbo.Permisos') IS NULL
    CREATE TABLE dbo.Permisos
    (
        Permiso varchar(20) NOT NULL CONSTRAINT PK_Permisos PRIMARY KEY,
        Orden   int         NOT NULL CONSTRAINT DF_Permisos_Orden DEFAULT (0)
    );
GO

IF OBJECT_ID('dbo.FuncionesMascara') IS NULL
    CREATE TABLE dbo.FuncionesMascara
    (
        Funcion varchar(80) NOT NULL CONSTRAINT PK_FuncionesMascara PRIMARY KEY,
        Orden   int         NOT NULL CONSTRAINT DF_FuncionesMascara_Orden DEFAULT (0)
    );
GO

IF OBJECT_ID('dbo.Acciones') IS NULL
    CREATE TABLE dbo.Acciones
    (
        Accion varchar(20) NOT NULL CONSTRAINT PK_Acciones PRIMARY KEY,
        Orden  int         NOT NULL CONSTRAINT DF_Acciones_Orden DEFAULT (0)
    );
GO

-- Datos de la transacción de ejemplo que /api/firma/xmldsig firma y verifica.
IF OBJECT_ID('dbo.XmlDsigEjemplo') IS NULL
    CREATE TABLE dbo.XmlDsigEjemplo
    (
        EjemploID int            NOT NULL CONSTRAINT PK_XmlDsigEjemplo PRIMARY KEY,
        ClienteID int            NOT NULL,
        Monto     decimal(18, 2) NOT NULL,
        Tipo      nvarchar(30)   NOT NULL
    );
GO

IF OBJECT_ID('dbo.AltasFormulario') IS NULL
    CREATE TABLE dbo.AltasFormulario
    (
        Tabla    varchar(30)  NOT NULL CONSTRAINT PK_AltasFormulario PRIMARY KEY,
        ClaveId  varchar(30)  NOT NULL,
        Titulo   nvarchar(60) NOT NULL,
        Singular nvarchar(30) NOT NULL,
        Orden    int          NOT NULL CONSTRAINT DF_AltasFormulario_Orden DEFAULT (0)
    );
GO

IF OBJECT_ID('dbo.AltasCampos') IS NULL
    CREATE TABLE dbo.AltasCampos
    (
        Tabla    varchar(30)  NOT NULL CONSTRAINT FK_AltasCampos_Formulario
                              REFERENCES dbo.AltasFormulario (Tabla),
        Campo    varchar(30)  NOT NULL,
        Etiqueta nvarchar(40) NOT NULL,
        Tipo     varchar(20)  NOT NULL,
        Ejemplo  nvarchar(60) NOT NULL,
        Orden    int          NOT NULL CONSTRAINT DF_AltasCampos_Orden DEFAULT (0),
        CONSTRAINT PK_AltasCampos PRIMARY KEY (Tabla, Campo)
    );
GO

-- ---------- tipos de transacción ----------
IF NOT EXISTS (SELECT 1 FROM dbo.TiposTransaccion)
BEGIN
    INSERT dbo.TiposTransaccion (Nombre, Orden) VALUES
        (N'Transferencia', 1),
        (N'Deposito', 2),
        (N'Retiro', 3),
        (N'Pago servicio', 4);
END
GO

-- ---------- tablas, columnas enmascarables, permisos, acciones y funciones ----------
IF NOT EXISTS (SELECT 1 FROM dbo.TablasNegocio)
BEGIN
    INSERT dbo.TablasNegocio (Tabla, TablaBD, Orden) VALUES
        ('clientes',      'dbo.Clientes',      1),
        ('transacciones', 'dbo.Transacciones', 2),
        ('empleados',     'dbo.Empleados',     3);
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.ColumnasMascara)
BEGIN
    INSERT dbo.ColumnasMascara (Tabla, Columna, Orden) VALUES
        ('Clientes',  'CI',               1),
        ('Clientes',  'Email',            2),
        ('Clientes',  'NumeroTarjeta',    3),
        ('Clientes',  'SaldoCuenta',      4),
        ('Clientes',  'Telefono',         5),
        ('Empleados', 'CI',               1),
        ('Empleados', 'EmailCorporativo', 2),
        ('Empleados', 'Salario',          3);
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.Permisos)
BEGIN
    INSERT dbo.Permisos (Permiso, Orden) VALUES
        ('SELECT', 1), ('INSERT', 2), ('UPDATE', 3), ('DELETE', 4);
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.Acciones)
BEGIN
    INSERT dbo.Acciones (Accion, Orden) VALUES
        ('GRANT', 1), ('DENY', 2), ('REVOKE', 3);
END
GO

-- Las funciones de enmascaramiento dinámico que la consola puede aplicar.
IF NOT EXISTS (SELECT 1 FROM dbo.FuncionesMascara)
BEGIN
    INSERT dbo.FuncionesMascara (Funcion, Orden) VALUES
        ('default()', 1),
        ('email()', 2),
        ('random(1, 9999)', 3),
        ('partial(0,"XXXX-XXXX-XXXX-",4)', 4),
        ('partial(0,"XXXX",4)', 5),
        ('partial(2,"XXXXXXX",0)', 6);
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.XmlDsigEjemplo)
BEGIN
    INSERT dbo.XmlDsigEjemplo (EjemploID, ClienteID, Monto, Tipo) VALUES
        (1, 1, 15420.50, N'TRANSFERENCIA');
END
GO

-- ---------- formularios de alta ----------
IF NOT EXISTS (SELECT 1 FROM dbo.AltasFormulario)
BEGIN
    INSERT dbo.AltasFormulario (Tabla, ClaveId, Titulo, Singular, Orden) VALUES
        ('clientes',  'clienteId',  N'Nuevo cliente',  N'cliente',  1),
        ('empleados', 'empleadoId', N'Nuevo empleado', N'empleado', 2);
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.AltasCampos)
BEGIN
    INSERT dbo.AltasCampos (Tabla, Campo, Etiqueta, Tipo, Ejemplo, Orden) VALUES
        ('clientes',  'nombre',   N'Nombre',    'text',   N'Ana Quispe',                    1),
        ('clientes',  'ci',       N'CI',        'text',   N'1122334',                       2),
        ('clientes',  'email',    N'Email',     'email',  N'ana@correo.bo',                 3),
        ('clientes',  'telefono', N'Teléfono',  'text',   N'71234567',                      4),
        ('clientes',  'tarjeta',  N'Tarjeta',   'text',   N'4532-0000-0000-9999',           5),
        ('clientes',  'saldo',    N'Saldo',     'number', N'0',                             6),
        ('empleados', 'nombre',   N'Nombre',    'text',   N'Carlos Flores',                 1),
        ('empleados', 'ci',       N'CI',        'text',   N'1122334',                       2),
        ('empleados', 'cargo',    N'Cargo',     'text',   N'Cajero',                        3),
        ('empleados', 'salario',  N'Salario',   'number', N'4800',                          4),
        ('empleados', 'email',    N'Email corporativo', 'email', N'c.flores@bancoandino.bo', 5);
END
GO

-- ---------- lectura para la aplicación ----------
-- La consola lee los catálogos con su propia cuenta; los roles siguen sin
-- verlos porque la app no suplanta a nadie para esta consulta.
GRANT SELECT ON dbo.TiposTransaccion TO app_bancoandino;
GRANT SELECT ON dbo.TablasNegocio     TO app_bancoandino;
GRANT SELECT ON dbo.ColumnasMascara    TO app_bancoandino;
GRANT SELECT ON dbo.Permisos           TO app_bancoandino;
GRANT SELECT ON dbo.Acciones           TO app_bancoandino;
GRANT SELECT ON dbo.FuncionesMascara   TO app_bancoandino;
GRANT SELECT ON dbo.XmlDsigEjemplo     TO app_bancoandino;
GRANT SELECT ON dbo.AltasFormulario    TO app_bancoandino;
GRANT SELECT ON dbo.AltasCampos        TO app_bancoandino;
GO

SELECT 'TiposTransaccion' AS catalogo, COUNT(*) AS filas FROM dbo.TiposTransaccion
UNION ALL SELECT 'TablasNegocio', COUNT(*) FROM dbo.TablasNegocio
UNION ALL SELECT 'ColumnasMascara', COUNT(*) FROM dbo.ColumnasMascara
UNION ALL SELECT 'Permisos', COUNT(*) FROM dbo.Permisos
UNION ALL SELECT 'Acciones', COUNT(*) FROM dbo.Acciones
UNION ALL SELECT 'FuncionesMascara', COUNT(*) FROM dbo.FuncionesMascara
UNION ALL SELECT 'XmlDsigEjemplo', COUNT(*) FROM dbo.XmlDsigEjemplo
UNION ALL SELECT 'AltasFormulario', COUNT(*) FROM dbo.AltasFormulario
UNION ALL SELECT 'AltasCampos', COUNT(*) FROM dbo.AltasCampos;
GO
