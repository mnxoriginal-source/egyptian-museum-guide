using System.Security.Claims;
using System.Text;
using System.Text.Encodings.Web;
using MuseumGuide_API.Data;
using MuseumGuide_API.DTOs;
using MuseumGuide_API.Infrastructure;
using MuseumGuide_API.Models;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using Microsoft.IdentityModel.JsonWebTokens;
using Microsoft.IdentityModel.Tokens;

namespace MuseumGuide_API.Services
{
    public interface ITokenService
    {
        (string Token, DateTimeOffset ExpiresAt) CreateStaffToken(ApplicationUser user, IEnumerable<string> roles);
    }

    public class TokenService(IOptions<JwtOptions> options, TimeProvider clock) : ITokenService
    {
        public static SymmetricSecurityKey SigningKey(JwtOptions jwt)
        {
            if (string.IsNullOrWhiteSpace(jwt.SigningKey) || jwt.SigningKey.Length < 32)
                throw new InvalidOperationException("Jwt:SigningKey must be at least 32 characters. Run run\\setup-once.ps1 or set it with dotnet user-secrets.");
            return new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwt.SigningKey));
        }

        public (string Token, DateTimeOffset ExpiresAt) CreateStaffToken(ApplicationUser user, IEnumerable<string> roles)
        {
            var jwt = options.Value;
            var now = clock.GetUtcNow();
            var expires = now.AddHours(jwt.AccessTokenHours);
            var claims = new List<Claim>
            {
                new(ClaimTypes.NameIdentifier, user.Id),
                new(JwtRegisteredClaimNames.Email, user.Email ?? ""),
                new("security_stamp", user.SecurityStamp ?? ""),
                new(JwtRegisteredClaimNames.Jti, Guid.NewGuid().ToString("N")),
            };
            claims.AddRange(roles.Select(r => new Claim(ClaimTypes.Role, r)));
            var descriptor = new SecurityTokenDescriptor
            {
                Issuer = jwt.Issuer,
                Audience = jwt.Audience,
                Subject = new ClaimsIdentity(claims),
                NotBefore = now.UtcDateTime,
                IssuedAt = now.UtcDateTime,
                Expires = expires.UtcDateTime,
                SigningCredentials = new SigningCredentials(SigningKey(jwt), SecurityAlgorithms.HmacSha256),
            };
            return (new JsonWebTokenHandler { MapInboundClaims = false }.CreateToken(descriptor), expires);
        }
    }

    public interface IStaffAuthService
    {
        Task<LoginResponse> LoginAsync(LoginRequest request, CancellationToken ct);
        Task<StaffUserDto> MeAsync(string userId, CancellationToken ct);
    }

    public class StaffAuthService(UserManager<ApplicationUser> users, ITokenService tokens) : IStaffAuthService
    {
        public async Task<LoginResponse> LoginAsync(LoginRequest request, CancellationToken ct)
        {
            var user = await users.FindByEmailAsync(request.Email.Trim());
            if (user is null || !user.IsActive) throw new ApiException(401, "invalid_credentials");
            if (await users.IsLockedOutAsync(user)) throw new ApiException(423, "account_locked");
            if (!await users.CheckPasswordAsync(user, request.Password))
            {
                await users.AccessFailedAsync(user);
                throw new ApiException(401, "invalid_credentials");
            }
            await users.ResetAccessFailedCountAsync(user);
            var roles = await users.GetRolesAsync(user);
            if (!roles.Contains(Roles.Admin) && !roles.Contains(Roles.Staff)) throw new ApiException(403, "not_staff");
            var (token, expires) = tokens.CreateStaffToken(user, roles);
            return new LoginResponse(token, expires, new StaffUserDto(user.Id, user.Email ?? "", user.FullName, [.. roles]));
        }

        public async Task<StaffUserDto> MeAsync(string userId, CancellationToken ct)
        {
            var user = await users.FindByIdAsync(userId) ?? throw new ApiException(401, "sign_in_required");
            var roles = await users.GetRolesAsync(user);
            return new StaffUserDto(user.Id, user.Email ?? "", user.FullName, [.. roles]);
        }
    }

    /// <summary>
    /// Authenticates museum visitors by the opaque visit token in the X-Museum-Session header.
    /// The token is hashed and checked against VisitSessions on every request: expiry, session
    /// revocation and code revocation all take effect immediately.
    /// </summary>
    public class VisitSessionAuthHandler(
        IOptionsMonitor<AuthenticationSchemeOptions> options,
        ILoggerFactory logger,
        UrlEncoder encoder,
        AppDbContext db,
        TimeProvider clock) : AuthenticationHandler<AuthenticationSchemeOptions>(options, logger, encoder)
    {
        public const string SchemeName = "MuseumSession";
        public const string Header = "X-Museum-Session";
        private const string StatusKey = "museum_session_status";

        protected override async Task<AuthenticateResult> HandleAuthenticateAsync()
        {
            var token = Request.Headers[Header].ToString();
            if (token.Length is < 32 or > 128) return Fail("missing");
            var hash = AccessCodes.Sha256Hex(token);
            var session = await db.VisitSessions.Include(s => s.AccessCode).FirstOrDefaultAsync(s => s.TokenHash == hash, Context.RequestAborted);
            if (session is null) return Fail("invalid");
            if (session.RevokedAt is not null || session.AccessCode?.RevokedAt is not null) return Fail("revoked");
            var now = clock.GetUtcNow();
            if (session.ExpiresAt <= now) return Fail("expired");

            if (session.LastSeenAt is null || now - session.LastSeenAt > TimeSpan.FromMinutes(1))
            {
                session.LastSeenAt = now;
                await db.SaveChangesAsync(Context.RequestAborted);
            }
            var identity = new ClaimsIdentity(
                [
                    new Claim(ClaimTypes.NameIdentifier, session.Id.ToString()),
                    new Claim(ClaimTypes.Role, Roles.Visitor),
                    new Claim("visit_expires_at", session.ExpiresAt.ToString("O")),
                ], SchemeName);
            return AuthenticateResult.Success(new AuthenticationTicket(new ClaimsPrincipal(identity), SchemeName));
        }

        private AuthenticateResult Fail(string status)
        {
            Context.Items[StatusKey] = status;
            return AuthenticateResult.Fail("museum session " + status);
        }

        protected override async Task HandleChallengeAsync(AuthenticationProperties properties)
        {
            var status = Context.Items[StatusKey] as string ?? "missing";
            Response.StatusCode = 401;
            await Response.WriteAsJsonAsync(new Dictionary<string, string> { ["error"] = "session_" + status, ["status"] = status });
        }
    }

    public static class ClaimsExtensions
    {
        public static Guid VisitSessionId(this ClaimsPrincipal user) =>
            Guid.TryParse(user.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : throw new ApiException(401, "session_missing");

        public static string UserId(this ClaimsPrincipal user) =>
            user.FindFirstValue(ClaimTypes.NameIdentifier) ?? throw new ApiException(401, "sign_in_required");
    }
}
