using System.Security.Claims;
using System.Text.Json;
using System.Text.Json.Serialization;
using System.Threading.RateLimiting;
using MuseumGuide_API.Controllers;
using MuseumGuide_API.Data;
using MuseumGuide_API.Infrastructure;
using MuseumGuide_API.Models;
using MuseumGuide_API.Services;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.FileProviders;
using Microsoft.IdentityModel.Tokens;
using Microsoft.OpenApi;

namespace MuseumGuide_API
{
    public class Program
    {
        public static void Main(string[] args)
        {
            var builder = WebApplication.CreateBuilder(args);
            var config = builder.Configuration;

            // ── Options ──
            builder.Services.Configure<JwtOptions>(config.GetSection(JwtOptions.Section));
            builder.Services.Configure<AppOptions>(config.GetSection(AppOptions.Section));
            builder.Services.Configure<UploadOptions>(config.GetSection(UploadOptions.Section));
            builder.Services.Configure<BootstrapOptions>(config.GetSection(BootstrapOptions.Section));
            builder.Services.Configure<AiOptions>(config.GetSection(AiOptions.Section));
            builder.Services.Configure<PaymobOptions>(config.GetSection(PaymobOptions.Section));
            builder.Services.Configure<AccessOptions>(config.GetSection(AccessOptions.Section));
            var jwt = config.GetSection(JwtOptions.Section).Get<JwtOptions>() ?? new JwtOptions();
            // Refuse to start without a signing key, rather than answering every request with internal_error.
            if (!EF.IsDesignTime) TokenService.SigningKey(jwt);

            // ── Database ──
            builder.Services.AddDbContext<AppDbContext>(o => o.UseSqlServer(config.GetConnectionString("DefaultConnection")));

            // ── Identity (staff only; no public registration) ──
            builder.Services.AddIdentityCore<ApplicationUser>(o =>
                {
                    o.User.RequireUniqueEmail = true;
                    o.Password.RequiredLength = 8;
                    o.Password.RequireDigit = true;
                    o.Password.RequireLowercase = true;
                    o.Password.RequireUppercase = true;
                    o.Password.RequireNonAlphanumeric = false;
                    o.Lockout.MaxFailedAccessAttempts = 5;
                    o.Lockout.DefaultLockoutTimeSpan = TimeSpan.FromMinutes(15);
                    o.Lockout.AllowedForNewUsers = true;
                })
                .AddRoles<IdentityRole>()
                .AddEntityFrameworkStores<AppDbContext>();

            // ── Authentication: JWT for staff, opaque visit token for visitors ──
            builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
                .AddJwtBearer(o =>
                {
                    o.MapInboundClaims = false;
                    o.TokenValidationParameters = new TokenValidationParameters
                    {
                        ValidateIssuer = true,
                        ValidIssuer = jwt.Issuer,
                        ValidateAudience = true,
                        ValidAudience = jwt.Audience,
                        ValidateIssuerSigningKey = true,
                        // The EF design-time tools build the host without secrets; never used to validate real tokens.
                        IssuerSigningKey = EF.IsDesignTime ? new SymmetricSecurityKey(new byte[32]) : TokenService.SigningKey(jwt),
                        ValidateLifetime = true,
                        ClockSkew = TimeSpan.FromSeconds(30),
                        NameClaimType = ClaimTypes.NameIdentifier,
                        RoleClaimType = ClaimTypes.Role,
                        ValidAlgorithms = [SecurityAlgorithms.HmacSha256],
                        RequireExpirationTime = true,
                        RequireSignedTokens = true,
                    };
                    o.Events = new JwtBearerEvents
                    {
                        // Deactivated users, revoked roles and password changes end existing tokens.
                        OnTokenValidated = async ctx =>
                        {
                            var id = ctx.Principal?.FindFirstValue(ClaimTypes.NameIdentifier);
                            var stamp = ctx.Principal?.FindFirstValue("security_stamp");
                            var users = ctx.HttpContext.RequestServices.GetRequiredService<UserManager<ApplicationUser>>();
                            var user = id is null ? null : await users.FindByIdAsync(id);
                            if (user is null || !user.IsActive || user.SecurityStamp != stamp) ctx.Fail("Session is no longer valid.");
                        },
                    };
                })
                .AddScheme<AuthenticationSchemeOptions, VisitSessionAuthHandler>(VisitSessionAuthHandler.SchemeName, null);

            builder.Services.AddAuthorization(o =>
            {
                // Every endpoint requires a staff login unless it says otherwise.
                o.FallbackPolicy = new AuthorizationPolicyBuilder().RequireAuthenticatedUser().Build();
                o.AddPolicy(Policies.Visitor, p => p.AddAuthenticationSchemes(VisitSessionAuthHandler.SchemeName).RequireRole(Roles.Visitor));
                o.AddPolicy(Policies.Staff, p => p.AddAuthenticationSchemes(JwtBearerDefaults.AuthenticationScheme).RequireRole(Roles.Admin, Roles.Staff));
                o.AddPolicy(Policies.Admin, p => p.AddAuthenticationSchemes(JwtBearerDefaults.AuthenticationScheme).RequireRole(Roles.Admin));
            });

            // ── CORS (only for the Flutter web build during development) ──
            var origins = config.GetSection("Cors:AllowedOrigins").Get<string[]>() ?? [];
            builder.Services.AddCors(o => o.AddPolicy("web", p =>
            {
                if (origins.Length > 0) p.WithOrigins(origins).AllowAnyHeader().AllowAnyMethod();
            }));

            // ── Rate limiting ──
            var access = config.GetSection(AccessOptions.Section).Get<AccessOptions>() ?? new AccessOptions();
            var ai = config.GetSection(AiOptions.Section).Get<AiOptions>() ?? new AiOptions();
            var loginLimit = config.GetValue("RateLimiting:LoginPermitPerMinute", 30);
            builder.Services.AddRateLimiter(o =>
            {
                o.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
                o.OnRejected = async (ctx, ct) =>
                    await ctx.HttpContext.Response.WriteAsJsonAsync(new Dictionary<string, string> { ["error"] = "rate_limited", ["status"] = "rate_limited" }, ct);
                static string Ip(HttpContext c) => c.Connection.RemoteIpAddress?.ToString() ?? "unknown";
                o.AddPolicy(RateLimits.Redeem, c => RateLimitPartition.GetFixedWindowLimiter(Ip(c),
                    _ => new FixedWindowRateLimiterOptions { PermitLimit = access.RedeemAttemptsPerTenMinutes, Window = TimeSpan.FromMinutes(10) }));
                o.AddPolicy(RateLimits.Login, c => RateLimitPartition.GetFixedWindowLimiter(Ip(c),
                    _ => new FixedWindowRateLimiterOptions { PermitLimit = loginLimit, Window = TimeSpan.FromMinutes(1) }));
                o.AddPolicy(RateLimits.Companion, c => RateLimitPartition.GetFixedWindowLimiter(
                    c.User.FindFirstValue(ClaimTypes.NameIdentifier) ?? Ip(c),
                    _ => new FixedWindowRateLimiterOptions { PermitLimit = ai.RequestsPerTenMinutes, Window = TimeSpan.FromMinutes(10) }));
            });

            // ── MVC: snake_case JSON to match the mobile app ──
            builder.Services.AddControllers()
                .AddJsonOptions(o =>
                {
                    o.JsonSerializerOptions.PropertyNamingPolicy = JsonNamingPolicy.SnakeCaseLower;
                    o.JsonSerializerOptions.DictionaryKeyPolicy = JsonNamingPolicy.SnakeCaseLower;
                    o.JsonSerializerOptions.Converters.Add(new JsonStringEnumConverter(JsonNamingPolicy.SnakeCaseLower));
                })
                .ConfigureApiBehaviorOptions(o => o.InvalidModelStateResponseFactory = _ =>
                    new BadRequestObjectResult(new Dictionary<string, string> { ["error"] = "invalid_parameters" }));
            builder.Services.AddExceptionHandler<GlobalExceptionHandler>();
            builder.Services.AddProblemDetails();
            builder.Services.Configure<ForwardedHeadersOptions>(o =>
            {
                o.ForwardedHeaders = ForwardedHeaders.XForwardedFor | ForwardedHeaders.XForwardedProto;
                // Only trust X-Forwarded-* from configured reverse proxies, so clients cannot spoof their IP.
                foreach (var proxy in config.GetSection("App:TrustedProxies").Get<string[]>() ?? [])
                    if (System.Net.IPAddress.TryParse(proxy, out var ip)) o.KnownProxies.Add(ip);
            });

            // ── Application services ──
            builder.Services.AddSingleton(TimeProvider.System);
            builder.Services.AddSingleton<ITokenService, TokenService>();
            builder.Services.AddSingleton<IFileStorage, LocalFileStorage>();
            builder.Services.AddSingleton<ICompanionModel, ClaudeCompanionModel>();
            builder.Services.AddScoped<IStaffAuthService, StaffAuthService>();
            builder.Services.AddScoped<IAccessService, AccessService>();
            builder.Services.AddScoped<ICatalogService, CatalogService>();
            builder.Services.AddScoped<IVisitorDataService, VisitorDataService>();
            builder.Services.AddScoped<ICompanionService, CompanionService>();
            builder.Services.AddScoped<IDonationService, DonationService>();
            builder.Services.AddScoped<IStaffService, StaffService>();
            builder.Services.AddHttpClient("paymob", h => h.Timeout = TimeSpan.FromSeconds(20));

            // ── Swagger ──
            builder.Services.AddEndpointsApiExplorer();
            builder.Services.AddSwaggerGen(o =>
            {
                o.SwaggerDoc("v1", new OpenApiInfo { Title = "Egyptian Museum Guide API", Version = "v1" });
                o.AddSecurityDefinition("Bearer", new OpenApiSecurityScheme
                {
                    Type = SecuritySchemeType.Http, Scheme = "bearer", BearerFormat = "JWT",
                    Description = "Staff token from POST /api/auth/login",
                });
                o.AddSecurityDefinition("MuseumSession", new OpenApiSecurityScheme
                {
                    Type = SecuritySchemeType.ApiKey, In = ParameterLocation.Header, Name = VisitSessionAuthHandler.Header,
                    Description = "Visit token from POST /api/access/redeem",
                });
                o.AddSecurityRequirement(_ => new OpenApiSecurityRequirement
                {
                    [new OpenApiSecuritySchemeReference("Bearer")] = [],
                    [new OpenApiSecuritySchemeReference("MuseumSession")] = [],
                });
                var xml = Path.Combine(AppContext.BaseDirectory, "MuseumGuide_API.xml");
                if (File.Exists(xml)) o.IncludeXmlComments(xml);
            });

            var app = builder.Build();

            app.UseForwardedHeaders();
            app.UseExceptionHandler();
            app.UseStatusCodePages();

            if (app.Environment.IsDevelopment())
            {
                app.UseSwagger();
                app.UseSwaggerUI(o => o.DocumentTitle = "Egyptian Museum Guide API");
            }
            else
            {
                app.UseHsts();
            }
            if (config.GetValue("App:UseHttpsRedirection", true)) app.UseHttpsRedirection();

            app.Use(async (ctx, next) =>
            {
                ctx.Response.Headers["X-Content-Type-Options"] = "nosniff";
                ctx.Response.Headers["X-Frame-Options"] = "DENY";
                ctx.Response.Headers["Referrer-Policy"] = "no-referrer";
                await next();
            });

            // Uploaded images, narration and 3D models are public, read-only files.
            var storage = app.Services.GetRequiredService<IFileStorage>();
            app.UseStaticFiles(new StaticFileOptions
            {
                FileProvider = new PhysicalFileProvider(storage.RootPath),
                RequestPath = LocalFileStorage.PublicPrefix.TrimEnd('/'),
                ServeUnknownFileTypes = false,
                ContentTypeProvider = new Microsoft.AspNetCore.StaticFiles.FileExtensionContentTypeProvider
                {
                    Mappings = { [".glb"] = "model/gltf-binary", [".m4a"] = "audio/mp4" },
                },
            });

            app.UseCors("web");
            app.UseRateLimiter();
            app.UseAuthentication();
            app.UseAuthorization();

            app.MapControllers();
            app.MapGet("/health", async (AppDbContext db, CancellationToken ct) =>
                    await db.Database.CanConnectAsync(ct) ? Results.Ok(new { status = "Healthy" }) : Results.Problem("Database unavailable", statusCode: 503))
                .AllowAnonymous();

            Startup.InitializeAsync(app).GetAwaiter().GetResult();
            app.Run();
        }
    }
}
