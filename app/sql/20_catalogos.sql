/* =========================================================
   Catálogos de la consola - BancoAndino
   Lo que la consola mostraba escrito en el HTML y en app.js
   (usuarios de prueba, tipos de transacción y la definición de
   los formularios de alta) vive ahora en el motor. La
   aplicación solo lee estas tablas: no queda ningún cliente,
   empleado ni tipo de operación fijo en el frontend.

   Idempotente: se puede reejecutar sin duplicar filas.
   En Windows, ejecutar con:  sqlcmd -f 65001 -i 20_catalogos.sql
   (sin -f 65001, sqlcmd lee el archivo en la página de códigos de la
   consola y "Teléfono" queda guardado como "TelÃ©fono").
   ========================================================= */
USE BancoAndino;
GO

IF OBJECT_ID('dbo.UsuariosDemo') IS NULL
    CREATE TABLE dbo.UsuariosDemo
    (
        Usuario varchar(30)   NOT NULL CONSTRAINT PK_UsuariosDemo PRIMARY KEY,
        Clave   varchar(60)   NOT NULL,
        Rol     varchar(30)   NOT NULL,
        Nota    nvarchar(120) NULL
    );
GO

IF OBJECT_ID('dbo.TiposTransaccion') IS NULL
    CREATE TABLE dbo.TiposTransaccion
    (
        TipoID int           NOT NULL IDENTITY(1, 1) CONSTRAINT PK_TiposTransaccion PRIMARY KEY,
        Nombre nvarchar(40)  NOT NULL CONSTRAINT UQ_TiposTransaccion UNIQUE,
        Orden  int           NOT NULL CONSTRAINT DF_TiposTransaccion_Orden DEFAULT (0)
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

-- ---------- usuarios de prueba ----------
IF NOT EXISTS (SELECT 1 FROM dbo.UsuariosDemo)
BEGIN
    INSERT dbo.UsuariosDemo (Usuario, Clave, Rol, Nota) VALUES
        ('ana',   'Cajero_Ana_2027#',    'Cajero',     N've datos enmascarados'),
        ('admin', 'Dba_Admin_2027#',     'DBA',        NULL),
        ('luis',  'Super_Luis_2027#',    'Supervisor', NULL),
        ('maria', 'Riesgos_Maria_2027#', 'Riesgos',    N'tiene UNMASK'),
        ('sofia', 'Auditoria_Sofia_2027#', 'Auditor',  N'audita sin administrar');
END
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
GRANT SELECT ON dbo.UsuariosDemo    TO app_bancoandino;
GRANT SELECT ON dbo.TiposTransaccion TO app_bancoandino;
GRANT SELECT ON dbo.AltasFormulario TO app_bancoandino;
GRANT SELECT ON dbo.AltasCampos     TO app_bancoandino;
GO

SELECT 'UsuariosDemo' AS catalogo, COUNT(*) AS filas FROM dbo.UsuariosDemo
UNION ALL SELECT 'TiposTransaccion', COUNT(*) FROM dbo.TiposTransaccion
UNION ALL SELECT 'AltasFormulario', COUNT(*) FROM dbo.AltasFormulario
UNION ALL SELECT 'AltasCampos', COUNT(*) FROM dbo.AltasCampos;
GO
