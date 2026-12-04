using MuseumGuide_API.Data;
using MuseumGuide_API.DTOs;
using MuseumGuide_API.Infrastructure;
using MuseumGuide_API.Models;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace MuseumGuide_API.Services
{
    public record RedeemResult(string Status, string? SessionToken = null, Guid? SessionId = null, DateTimeOffset? ExpiresAt = null);

    public record SessionCheck(string Status, Guid? SessionId = null, DateTimeOffset? ExpiresAt = null);

    public interface IAccessService
    {
        Task<RedeemResult> RedeemAsync(string? rawCode, string? clientIp, CancellationToken ct);
        Task<SessionCheck> ValidateAsync(string? token, CancellationToken ct);
        Task EndAsync(string? token, CancellationToken ct);

        Task<object> GenerateCodesAsync(GenerateCodesRequest request, string staffId, CancellationToken ct);
        Task<object> ListCodesAsync(int limit, CancellationToken ct);
        Task RevokeCodeAsync(Guid codeId, string staffId, CancellationToken ct);
        Task RevokeSessionAsync(Guid sessionId, string staffId, CancellationToken ct);
        Task<object> ActivityAsync(int limit, CancellationToken ct);
        Task<object> StatsAsync(CancellationToken ct);
    }

    public class AccessService(AppDbContext db, TimeProvider clock, IOptions<AppOptions> app, IOptions<JwtOptions> jwt) : IAccessService
    {
        private string Salt => string.IsNullOrEmpty(app.Value.FingerprintSalt) ? jwt.Value.SigningKey : app.Value.FingerprintSalt;

        private void Log(string ev, Guid? codeId = null, Guid? sessionId = null, string? actor = null, string? fingerprint = null) =>
            db.AccessEvents.Add(new AccessEvent { Event = ev, CodeId = codeId, SessionId = sessionId, ActorId = actor, ClientFingerprint = fingerprint, CreatedAt = clock.GetUtcNow() });

        public async Task<RedeemResult> RedeemAsync(string? rawCode, string? clientIp, CancellationToken ct)
        {
            var fingerprint = AccessCodes.ClientFingerprint(clientIp, Salt);
            var code = AccessCodes.Normalize(rawCode);
            if (code is null)
            {
                Log("redeem_invalid", fingerprint: fingerprint);
                await db.SaveChangesAsync(ct);
                return new RedeemResult("invalid");
            }
            var hash = AccessCodes.Sha256Hex(code);
            var now = clock.GetUtcNow();

            await using var tx = await db.Database.BeginTransactionAsync(ct);
            // Single atomic UPDATE: only one caller can flip UsedAt for a given code.
            var claimed = await db.AccessCodes
                .Where(c => c.CodeHash == hash && c.UsedAt == null && c.RevokedAt == null && c.ExpiresAt > now)
                .ExecuteUpdateAsync(s => s.SetProperty(c => c.UsedAt, now), ct);

            var row = await db.AccessCodes.AsNoTracking().FirstOrDefaultAsync(c => c.CodeHash == hash, ct);
            if (claimed == 0 || row is null)
            {
                await tx.RollbackAsync(ct);
                var status = row is null ? "invalid" : row.RevokedAt is not null ? "revoked" : row.UsedAt is not null ? "used" : "expired";
                Log("redeem_" + status, row?.Id, fingerprint: fingerprint);
                await db.SaveChangesAsync(ct);
                return new RedeemResult(status);
            }

            var token = AccessCodes.NewSessionToken();
            var expires = new[] { row.ExpiresAt, now.AddMinutes(row.SessionMinutes) }.Min();
            var session = new VisitSession
            {
                Id = Guid.NewGuid(),
                AccessCodeId = row.Id,
                TokenHash = AccessCodes.Sha256Hex(token),
                StartedAt = now,
                ExpiresAt = expires,
                LastSeenAt = now,
            };
            db.VisitSessions.Add(session);
            Log("redeem_authorized", row.Id, session.Id, fingerprint: fingerprint);
            await db.SaveChangesAsync(ct);
            await tx.CommitAsync(ct);
            // The plaintext token is returned exactly once; only its hash is stored.
            return new RedeemResult("authorized", token, session.Id, expires);
        }

        public async Task<SessionCheck> ValidateAsync(string? token, CancellationToken ct)
        {
            if (token is null || token.Length is < 32 or > 128) return new SessionCheck("invalid");
            var hash = AccessCodes.Sha256Hex(token);
            var s = await db.VisitSessions.Include(x => x.AccessCode).FirstOrDefaultAsync(x => x.TokenHash == hash, ct);
            if (s is null) return new SessionCheck("invalid");
            string status = s.RevokedAt is not null || s.AccessCode?.RevokedAt is not null ? "revoked"
                : s.ExpiresAt <= clock.GetUtcNow() ? "expired" : "active";
            if (status == "active")
            {
                s.LastSeenAt = clock.GetUtcNow();
            }
            else
            {
                Log("session_rejected", s.AccessCodeId, s.Id);
            }
            await db.SaveChangesAsync(ct);
            return new SessionCheck(status, s.Id, s.ExpiresAt);
        }

        public async Task EndAsync(string? token, CancellationToken ct)
        {
            if (token is null || token.Length is < 32 or > 128) return;
            var hash = AccessCodes.Sha256Hex(token);
            var s = await db.VisitSessions.FirstOrDefaultAsync(x => x.TokenHash == hash && x.RevokedAt == null, ct);
            if (s is null) return;
            s.RevokedAt = clock.GetUtcNow();
            Log("session_ended", s.AccessCodeId, s.Id);
            await db.SaveChangesAsync(ct);
        }

        // ---- Staff ------------------------------------------------------------------------

        public async Task<object> GenerateCodesAsync(GenerateCodesRequest r, string staffId, CancellationToken ct)
        {
            var now = clock.GetUtcNow();
            var expires = now.AddHours(r.ValidHours);
            var label = (r.Label ?? "").Trim();
            var plain = new List<(Guid Id, string Code)>();
            for (var i = 0; i < r.Count; i++)
            {
                var code = AccessCodes.Generate();
                var entity = new AccessCode
                {
                    Id = Guid.NewGuid(),
                    CodeHash = AccessCodes.Sha256Hex(code),
                    CodeHint = code[^2..],
                    Label = label,
                    ExpiresAt = expires,
                    SessionMinutes = r.SessionMinutes,
                    CreatedById = staffId,
                    CreatedAt = now,
                };
                db.AccessCodes.Add(entity);
                Log("code_created", entity.Id, actor: staffId);
                plain.Add((entity.Id, code));
            }
            await db.SaveChangesAsync(ct);
            // Plaintext codes are returned once for printing and are never stored.
            return new
            {
                Codes = plain.Select(p => new { p.Id, Code = AccessCodes.Format(p.Code) }),
                ExpiresAt = expires,
                r.SessionMinutes,
            };
        }

        public async Task<object> ListCodesAsync(int limit, CancellationToken ct)
        {
            var now = clock.GetUtcNow();
            var rows = await db.AccessCodes.AsNoTracking()
                .OrderByDescending(c => c.CreatedAt)
                .Take(Math.Clamp(limit, 1, 500))
                .Select(c => new
                {
                    c.Id, c.Label, c.CodeHint, c.ExpiresAt, c.UsedAt, c.RevokedAt, c.SessionMinutes, c.CreatedAt,
                    Sessions = c.Sessions.Select(s => new { s.Id, s.StartedAt, s.ExpiresAt, s.RevokedAt, s.LastSeenAt }).ToList(),
                })
                .ToListAsync(ct);
            return new
            {
                Codes = rows.Select(c => new
                {
                    c.Id, c.Label, c.CodeHint, c.ExpiresAt, c.UsedAt, c.RevokedAt, c.SessionMinutes, c.CreatedAt, c.Sessions,
                    Status = c.RevokedAt is not null ? "revoked" : c.UsedAt is not null ? "used" : c.ExpiresAt <= now ? "expired" : "unused",
                }),
            };
        }

        public async Task RevokeCodeAsync(Guid codeId, string staffId, CancellationToken ct)
        {
            var code = await db.AccessCodes.Include(c => c.Sessions).FirstOrDefaultAsync(c => c.Id == codeId, ct) ?? throw ApiException.NotFound();
            if (code.RevokedAt is not null) return;
            var now = clock.GetUtcNow();
            code.RevokedAt = now;
            // Revoking a code also ends any visit it already opened.
            foreach (var s in code.Sessions.Where(s => s.RevokedAt is null))
            {
                s.RevokedAt = now;
                s.RevokedById = staffId;
            }
            Log("code_revoked", code.Id, actor: staffId);
            await db.SaveChangesAsync(ct);
        }

        public async Task RevokeSessionAsync(Guid sessionId, string staffId, CancellationToken ct)
        {
            var s = await db.VisitSessions.FirstOrDefaultAsync(x => x.Id == sessionId, ct) ?? throw ApiException.NotFound();
            if (s.RevokedAt is not null) return;
            s.RevokedAt = clock.GetUtcNow();
            s.RevokedById = staffId;
            Log("session_revoked", s.AccessCodeId, s.Id, staffId);
            await db.SaveChangesAsync(ct);
        }

        public async Task<object> ActivityAsync(int limit, CancellationToken ct) => new
        {
            Events = await db.AccessEvents.AsNoTracking()
                .OrderByDescending(e => e.Id)
                .Take(Math.Clamp(limit, 1, 500))
                .Select(e => new { e.Id, e.Event, e.CodeId, e.SessionId, e.CreatedAt, e.ClientFingerprint })
                .ToListAsync(ct),
        };

        public async Task<object> StatsAsync(CancellationToken ct)
        {
            var now = clock.GetUtcNow();
            var since = now.AddHours(-24);
            string[] failed = ["redeem_invalid", "redeem_used", "redeem_expired", "redeem_revoked"];
            return new StatsDto(
                await db.Artifacts.CountAsync(ct),
                await db.VisitSessions.CountAsync(s => s.RevokedAt == null && s.ExpiresAt > now, ct),
                await db.AccessCodes.CountAsync(c => c.UsedAt == null && c.RevokedAt == null && c.ExpiresAt > now, ct),
                await db.AccessEvents.CountAsync(e => e.Event == "redeem_authorized" && e.CreatedAt >= since, ct),
                await db.AccessEvents.CountAsync(e => failed.Contains(e.Event) && e.CreatedAt >= since, ct),
                await db.Donations.CountAsync(d => d.PaymentStatus == DonationStatus.Pending, ct),
                await db.Donations.CountAsync(d => d.PaymentStatus == DonationStatus.Confirmed, ct));
        }
    }

    public record StatsDto(
        int Artifacts,
        int ActiveSessions,
        int UnusedCodes,
        [property: System.Text.Json.Serialization.JsonPropertyName("redemptions_24h")] int Redemptions24h,
        [property: System.Text.Json.Serialization.JsonPropertyName("failed_attempts_24h")] int FailedAttempts24h,
        int DonationsPending,
        int DonationsConfirmed);
}
