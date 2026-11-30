using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Xunit;

namespace BancoAndino.Tests;

/// RLS por sucursal: el motor filtra las filas y bloquea el alta en una
/// sucursal ajena. Las pruebas entran con la sesión real de cada rol; no
/// consultan la base por fuera de la aplicación.
public class RlsTests : IClassFixture<Fabrica>
{
    private readonly Fabrica _fabrica;

    public RlsTests(Fabrica fabrica) => _fabrica = fabrica;

    private async Task<HttpClient> ClienteConAsync(string usuario, string clave)
    {
        var c = _fabrica.CreateClient();
        var r = await c.PostAsJsonAsync("/api/login", new { usuario, password = clave });
        r.EnsureSuccessStatusCode();
        return c;
    }

    private static async Task<JsonElement> JsonAsync(HttpResponseMessage r)
        => JsonDocument.Parse(await r.Content.ReadAsStringAsync()).RootElement;

    private static int[] Sucursales(JsonElement cuerpo)
        => cuerpo.GetProperty("filas").EnumerateArray()
                 .Select(f => f.GetProperty("SucursalID").GetInt32())
                 .Distinct().OrderBy(x => x).ToArray();

    [Fact]
    public async Task Cajero_solo_ve_los_movimientos_de_su_sucursal()
    {
        var ana = await ClienteConAsync("ana", "Cajero_Ana_2027#");
        var r = await ana.GetAsync("/api/rls");

        Assert.Equal(HttpStatusCode.OK, r.StatusCode);
        var cuerpo = await JsonAsync(r);
        var filas = cuerpo.GetProperty("filas");

        Assert.True(filas.GetArrayLength() > 0);
        Assert.All(filas.EnumerateArray(),
            f => Assert.Equal(1, f.GetProperty("SucursalID").GetInt32()));
        Assert.Equal(new[] { 1 }, Sucursales(cuerpo));
        Assert.Equal("La Paz", cuerpo.GetProperty("sucursal_propia").GetString());
    }

    [Fact]
    public async Task Supervisor_solo_ve_los_movimientos_de_su_sucursal()
    {
        var luis = await ClienteConAsync("luis", "Super_Luis_2027#");
        var r = await luis.GetAsync("/api/rls");

        Assert.Equal(HttpStatusCode.OK, r.StatusCode);
        var cuerpo = await JsonAsync(r);

        Assert.Equal(new[] { 2 }, Sucursales(cuerpo));
        Assert.False(cuerpo.GetProperty("puede_insertar").GetBoolean());
    }

    [Fact]
    public async Task Riesgos_ve_todas_las_sucursales()
    {
        var maria = await ClienteConAsync("maria", "Riesgos_Maria_2027#");
        var r = await maria.GetAsync("/api/rls");

        Assert.Equal(HttpStatusCode.OK, r.StatusCode);
        Assert.Equal(new[] { 1, 2, 3 }, Sucursales(await JsonAsync(r)));
    }

    [Fact]
    public async Task Auditor_ve_las_tres_sucursales_y_no_puede_insertar()
    {
        var sofia = await ClienteConAsync("sofia", "Auditoria_Sofia_2027#");
        var r = await sofia.GetAsync("/api/rls");

        Assert.Equal(HttpStatusCode.OK, r.StatusCode);
        var cuerpo = await JsonAsync(r);

        // Sin fila en SucursalUsuario el predicado no restringe: ve las tres.
        Assert.Equal(new[] { 1, 2, 3 }, Sucursales(cuerpo));
        Assert.False(cuerpo.GetProperty("puede_insertar").GetBoolean());
    }

    [Fact]
    public async Task Cajero_no_puede_insertar_en_otra_sucursal()
    {
        var ana = await ClienteConAsync("ana", "Cajero_Ana_2027#");
        var r = await ana.PostAsJsonAsync("/api/rls/prueba", new { sucursalId = 2, monto = 10.00m });

        Assert.Equal(HttpStatusCode.Forbidden, r.StatusCode);
        var cuerpo = await JsonAsync(r);
        Assert.False(cuerpo.GetProperty("permitido").GetBoolean());
        Assert.True(cuerpo.GetProperty("revertido").GetBoolean());
        Assert.False(string.IsNullOrWhiteSpace(cuerpo.GetProperty("error").GetString()));
    }

    [Fact]
    public async Task Cajero_inserta_en_su_sucursal_pero_la_prueba_se_revierte()
    {
        var ana = await ClienteConAsync("ana", "Cajero_Ana_2027#");
        var antes = (await JsonAsync(await ana.GetAsync("/api/rls")))
            .GetProperty("filas").GetArrayLength();

        var r = await ana.PostAsJsonAsync("/api/rls/prueba", new { sucursalId = 1, monto = 25.50m });

        Assert.Equal(HttpStatusCode.OK, r.StatusCode);
        var cuerpo = await JsonAsync(r);
        Assert.True(cuerpo.GetProperty("permitido").GetBoolean());
        Assert.True(cuerpo.GetProperty("revertido").GetBoolean());
        Assert.True(cuerpo.GetProperty("movimientoId").GetInt32() > 0);

        // La transacción se revirtió: el conteo no cambió.
        var despues = (await JsonAsync(await ana.GetAsync("/api/rls")))
            .GetProperty("filas").GetArrayLength();
        Assert.Equal(antes, despues);
    }

    [Fact]
    public async Task Dba_ve_la_politica_pero_no_las_filas()
    {
        var admin = await ClienteConAsync("admin", "Dba_Admin_2027#");
        var r = await admin.GetAsync("/api/rls");

        Assert.Equal(HttpStatusCode.Forbidden, r.StatusCode);
        var cuerpo = await JsonAsync(r);
        Assert.True(cuerpo.GetProperty("denegado").GetBoolean());
        Assert.True(cuerpo.GetProperty("politica").GetArrayLength() >= 1);
        Assert.False(string.IsNullOrWhiteSpace(cuerpo.GetProperty("error").GetString()));
    }
}
