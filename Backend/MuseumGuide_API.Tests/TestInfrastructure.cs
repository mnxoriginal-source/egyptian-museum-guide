using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using MuseumGuide_API.Data;
using MuseumGuide_API.Services;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;

namespace MuseumGuide_API.Tests
{
    /// <summary>Stands in for Claude so tests never call a paid API.</summary>
    public sealed class FakeCompanionModel : ICompanionModel
    {
        public bool IsConfigured { get; set; } = true;
        public string? Answer { get; set; } = "The [rosetta-stone] helped decode hieroglyphs. See also [unknown-thing].";
        public string? LastSystem { get; private set; }
        public IReadOnlyList<ChatTurn>? LastTurns { get; private set; }

        public Task<string?> AskAsync(string system, IReadOnlyList<ChatTurn> turns, CancellationToken ct)
        {
            LastSystem = system;
            LastTurns = turns;
            return Task.FromResult(Answer);
        }
    }

    /// <summary>
    /// Boots the real API against a brand-new SQL Server database created by the real migrations,
    /// then drops it. Requires a local SQL Server (override with MUSEUM_TEST_SQLSERVER).
    /// </summary>
    public class ApiFactory : WebApplicationFactory<Program>, IAsyncLifetime
    {
        public const string AdminEmail = "admin@museum.test";
        public const string AdminPassword = "Admin#Pass123";

        private readonly string _dbName = "MuseumGuide_Tests_" + Guid.NewGuid().ToString("N")[..10];
        public string UploadsDirectory { get; } = Path.Combine(Path.GetTempPath(), "museum-tests-" + Guid.NewGuid().ToString("N"));
        public FakeCompanionModel Companion { get; } = new();
        protected virtual int RedeemLimit => 10_000;

        public string ConnectionString =>
            $"Server={Environment.GetEnvironmentVariable("MUSEUM_TEST_SQLSERVER") ?? "localhost"};Database={_dbName};Integrated Security=True;Encrypt=True;Trust Server Certificate=True";

        protected override void ConfigureWebHost(IWebHostBuilder builder)
        {
            builder.UseEnvironment("Testing");
            builder.UseSetting("ConnectionStrings:DefaultConnection", ConnectionString);
            builder.UseSetting("Jwt:SigningKey", "integration-tests-signing-key-0123456789-abcdefghijkl");
            builder.UseSetting("App:UseHttpsRedirection", "false");
            builder.UseSetting("Database:ApplyMigrationsOnStartup", "true");
            builder.UseSetting("Bootstrap:AdminEmail", AdminEmail);
            builder.UseSetting("Bootstrap:AdminPassword", AdminPassword);
            builder.UseSetting("Uploads:Directory", UploadsDirectory);
            builder.UseSetting("Access:RedeemAttemptsPerTenMinutes", RedeemLimit.ToString());
            builder.UseSetting("RateLimiting:LoginPermitPerMinute", "10000");
            builder.UseSetting("AI:RequestsPerTenMinutes", "10000");
            builder.ConfigureTestServices(s =>
            {
                s.RemoveAll<ICompanionModel>();
                s.AddSingleton<ICompanionModel>(Companion);
            });
        }

        public Task InitializeAsync()
        {
            _ = Services; // boot host: migrations, roles, catalog seed, admin
            return Task.CompletedTask;
        }

        async Task IAsyncLifetime.DisposeAsync()
        {
            using (var scope = Services.CreateScope())
            {
                var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
                await db.Database.EnsureDeletedAsync();
            }
            await base.DisposeAsync();
            try { Directory.Delete(UploadsDirectory, true); } catch (IOException) { } catch (UnauthorizedAccessException) { }
        }

        public AppDbContext Db() => Services.CreateScope().ServiceProvider.GetRequiredService<AppDbContext>();

        // ---- Helpers --------------------------------------------------------------------------

        public async Task<HttpClient> StaffClientAsync(string email = AdminEmail, string password = AdminPassword)
        {
            var client = CreateClient();
            var res = await client.PostAsJsonAsync("/api/auth/login", new { email, password });
            res.EnsureSuccessStatusCode();
            var body = await res.Content.ReadFromJsonAsync<JsonElement>();
            client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", body.GetProperty("access_token").GetString());
            return client;
        }

        public async Task<List<string>> GenerateCodesAsync(HttpClient staff, int count = 1, int validHours = 24, int sessionMinutes = 480)
        {
            var res = await staff.PostAsJsonAsync("/api/admin/codes", new { count, valid_hours = validHours, session_minutes = sessionMinutes, label = "test" });
            res.EnsureSuccessStatusCode();
            var body = await res.Content.ReadFromJsonAsync<JsonElement>();
            return body.GetProperty("codes").EnumerateArray().Select(c => c.GetProperty("code").GetString()!).ToList();
        }

        public async Task<(HttpClient Client, string Token)> VisitorClientAsync()
        {
            var staff = await StaffClientAsync();
            var code = (await GenerateCodesAsync(staff))[0];
            var client = CreateClient();
            var res = await client.PostAsJsonAsync("/api/access/redeem", new { code });
            res.EnsureSuccessStatusCode();
            var token = (await res.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("session_token").GetString()!;
            client.DefaultRequestHeaders.Add("X-Museum-Session", token);
            return (client, token);
        }
    }

    [CollectionDefinition(Name)]
    public class ApiCollection : ICollectionFixture<ApiFactory>
    {
        public const string Name = "api";
    }

    public static class JsonExtensions
    {
        public static async Task<JsonElement> JsonAsync(this HttpResponseMessage res) => await res.Content.ReadFromJsonAsync<JsonElement>();
        public static string Str(this JsonElement e, string name) => e.GetProperty(name).ToString();
    }
}
