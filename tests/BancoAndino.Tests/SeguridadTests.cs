using System.Net;
using System.Net.Http.Json;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Xunit;

namespace BancoAndino.Tests;

/// Cabezales de seguridad: los recibe también el HTML estático que sirve
/// la consola, no solo las respuestas de la API.
public class SeguridadTests : IClassFixture<Fabrica>
{
    private readonly Fabrica _fabrica;

    public SeguridadTests(Fabrica fabrica) => _fabrica = fabrica;

    [Fact]
    public async Task La_respuesta_lleva_cabezales_de_seguridad()
    {
        var c = _fabrica.CreateClient();
        var r = await c.GetAsync("/");

        Assert.Equal(HttpStatusCode.OK, r.StatusCode);

        Assert.Equal("nosniff", r.Headers.GetValues("X-Content-Type-Options").Single());
        Assert.Equal("DENY", r.Headers.GetValues("X-Frame-Options").Single());
        Assert.Equal("no-referrer", r.Headers.GetValues("Referrer-Policy").Single());

        var csp = r.Headers.GetValues("Content-Security-Policy").Single();
        Assert.Contains("default-src 'self'", csp);
        Assert.Contains("script-src 'self'", csp);
        Assert.Contains("frame-ancestors 'none'", csp);

        // En HTTP local (loopback) no se fija HSTS: rompería el preview.
        Assert.False(r.Headers.Contains("Strict-Transport-Security"));
    }
}

/// Fábrica con un límite de login chico para poder ver el 429 sin esperar
/// al límite real de producción.
public sealed class FabricaLoginLimitado : WebApplicationFactory<Program>
{
    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.UseEnvironment("Testing");
        builder.UseSetting("Seguridad:LoginIntentosPorMinuto", "3");
    }
}

public class LoginRateLimitTests : IClassFixture<FabricaLoginLimitado>
{
    private readonly FabricaLoginLimitado _fabrica;

    public LoginRateLimitTests(FabricaLoginLimitado fabrica) => _fabrica = fabrica;

    [Fact]
    public async Task El_cuarto_intento_en_un_minuto_devuelve_429()
    {
        var c = _fabrica.CreateClient();

        for (var i = 0; i < 3; i++)
        {
            var intento = await c.PostAsJsonAsync("/api/login",
                new { usuario = "nadie", password = "no-es-la-clave" });
            Assert.Equal(HttpStatusCode.Unauthorized, intento.StatusCode);
        }

        var limitado = await c.PostAsJsonAsync("/api/login",
            new { usuario = "nadie", password = "no-es-la-clave" });

        Assert.Equal(HttpStatusCode.TooManyRequests, limitado.StatusCode);
        Assert.Equal("60", limitado.Headers.GetValues("Retry-After").Single());
    }
}
