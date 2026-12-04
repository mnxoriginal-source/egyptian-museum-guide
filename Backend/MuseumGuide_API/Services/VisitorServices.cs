using System.Text.Json;
using MuseumGuide_API.Data;
using MuseumGuide_API.DTOs;
using MuseumGuide_API.Infrastructure;
using MuseumGuide_API.Models;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

namespace MuseumGuide_API.Services
{
    /// <summary>Favorites, visit progress and journeys, owned by the visit session.</summary>
    public interface IVisitorDataService
    {
        Task<IdListDto> FavoritesAsync(Guid session, CancellationToken ct);
        Task SetFavoriteAsync(Guid session, string artifactId, bool add, CancellationToken ct);
        Task<IdListDto> ProgressAsync(Guid session, CancellationToken ct);
        Task MarkVisitedAsync(Guid session, string artifactId, CancellationToken ct);
        Task SaveJourneyAsync(Guid session, Guid id, JourneyDto journey, CancellationToken ct);
    }

    public class VisitorDataService(AppDbContext db, TimeProvider clock) : IVisitorDataService
    {
        private async Task RequireArtifact(string id, CancellationToken ct)
        {
            if (!await db.Artifacts.AnyAsync(a => a.Id == id, ct)) throw ApiException.NotFound();
        }

        public async Task<IdListDto> FavoritesAsync(Guid session, CancellationToken ct) =>
            new(await db.Favorites.Where(f => f.VisitSessionId == session).OrderBy(f => f.CreatedAt).Select(f => f.ArtifactId).ToListAsync(ct));

        public async Task SetFavoriteAsync(Guid session, string artifactId, bool add, CancellationToken ct)
        {
            if (!add)
            {
                await db.Favorites.Where(f => f.VisitSessionId == session && f.ArtifactId == artifactId).ExecuteDeleteAsync(ct);
                return;
            }
            await RequireArtifact(artifactId, ct);
            if (await db.Favorites.AnyAsync(f => f.VisitSessionId == session && f.ArtifactId == artifactId, ct)) return;
            db.Favorites.Add(new Favorite { VisitSessionId = session, ArtifactId = artifactId, CreatedAt = clock.GetUtcNow() });
            await db.SaveChangesAsync(ct);
        }

        public async Task<IdListDto> ProgressAsync(Guid session, CancellationToken ct) =>
            new(await db.VisitedArtifacts.Where(v => v.VisitSessionId == session).OrderBy(v => v.VisitedAt).Select(v => v.ArtifactId).ToListAsync(ct));

        public async Task MarkVisitedAsync(Guid session, string artifactId, CancellationToken ct)
        {
            await RequireArtifact(artifactId, ct);
            if (await db.VisitedArtifacts.AnyAsync(v => v.VisitSessionId == session && v.ArtifactId == artifactId, ct)) return;
            db.VisitedArtifacts.Add(new VisitedArtifact { VisitSessionId = session, ArtifactId = artifactId, VisitedAt = clock.GetUtcNow() });
            await db.SaveChangesAsync(ct);
        }

        public async Task SaveJourneyAsync(Guid session, Guid id, JourneyDto j, CancellationToken ct)
        {
            if (id != j.Id) throw ApiException.BadRequest();
            var ids = j.ArtifactIds.Distinct().ToList();
            if (ids.Count == 0 || ids.Any(x => !QrPayload.IsValidId(x))) throw ApiException.BadRequest();
            var journey = await db.Journeys.FirstOrDefaultAsync(x => x.Id == id, ct);
            if (journey is not null && journey.VisitSessionId != session) throw ApiException.Forbidden();
            if (journey is null)
            {
                journey = new Journey { Id = id, VisitSessionId = session };
                db.Journeys.Add(journey);
            }
            journey.Title = j.Title ?? "";
            journey.DurationMinutes = j.DurationMinutes;
            journey.ArtifactIdsJson = JsonSerializer.Serialize(ids);
            journey.InterestsJson = JsonSerializer.Serialize(j.Interests ?? []);
            journey.CompletedIdsJson = JsonSerializer.Serialize((j.CompletedArtifactIds ?? []).Where(ids.Contains).Distinct());
            journey.StartedAt = j.StartedAt;
            journey.CompletedAt = j.CompletedAt;
            journey.UpdatedAt = clock.GetUtcNow();
            await db.SaveChangesAsync(ct);
        }
    }

    public interface IStaffService
    {
        Task<object> ListAsync(CancellationToken ct);
        Task<object> CreateOrGrantAsync(CreateStaffRequest r, CancellationToken ct);
        Task RevokeRoleAsync(string userId, string role, string actingAdminId, CancellationToken ct);
    }

    /// <summary>Admin-only management of staff accounts and roles.</summary>
    public class StaffService(UserManager<ApplicationUser> users, TimeProvider clock) : IStaffService
    {
        public async Task<object> ListAsync(CancellationToken ct)
        {
            var result = new List<object>();
            foreach (var role in Roles.All)
                foreach (var u in await users.GetUsersInRoleAsync(role))
                    result.Add(new { UserId = u.Id, Role = role == Roles.Staff ? "moderator" : "admin", u.Email, u.FullName, u.IsActive });
            return new { Staff = result };
        }

        /// <summary>Accepts the app's role names ("admin", "moderator" = staff).</summary>
        public static string MapRole(string role) => role.ToLowerInvariant() switch
        {
            "admin" => Roles.Admin,
            "moderator" or "staff" => Roles.Staff,
            _ => throw ApiException.BadRequest("invalid_role"),
        };

        public async Task<object> CreateOrGrantAsync(CreateStaffRequest r, CancellationToken ct)
        {
            var role = MapRole(r.Role);
            var email = r.Email.Trim();
            var user = await users.FindByEmailAsync(email);
            var created = false;
            if (user is null)
            {
                user = new ApplicationUser
                {
                    UserName = email, Email = email, EmailConfirmed = true,
                    FullName = r.FullName?.Trim() ?? "", CreatedAt = clock.GetUtcNow(),
                };
                var res = await users.CreateAsync(user, r.Password);
                if (!res.Succeeded) throw ApiException.BadRequest(res.Errors.Any(e => e.Code.StartsWith("Password")) ? "weak_password" : "invalid_parameters");
                created = true;
            }
            if (!await users.IsInRoleAsync(user, role)) await users.AddToRoleAsync(user, role);
            return new { Status = created ? "created" : "granted", UserId = user.Id, Role = r.Role.ToLowerInvariant() };
        }

        public async Task RevokeRoleAsync(string userId, string role, string actingAdminId, CancellationToken ct)
        {
            var mapped = MapRole(role);
            if (userId == actingAdminId && mapped == Roles.Admin) throw ApiException.BadRequest("cannot_revoke_self");
            var user = await users.FindByIdAsync(userId) ?? throw ApiException.NotFound("user_not_found");
            await users.RemoveFromRoleAsync(user, mapped);
            await users.UpdateSecurityStampAsync(user); // existing tokens stop working immediately
        }
    }
}
