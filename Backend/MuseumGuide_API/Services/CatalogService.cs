using MuseumGuide_API.Data;
using MuseumGuide_API.DTOs;
using MuseumGuide_API.Infrastructure;
using MuseumGuide_API.Models;
using Microsoft.EntityFrameworkCore;

namespace MuseumGuide_API.Services
{
    public interface ICatalogService
    {
        Task<CatalogDto> CatalogAsync(CancellationToken ct);
        Task<MapDto> MapAsync(CancellationToken ct);
        Task<IReadOnlyList<NotificationDto>> PublishedNotificationsAsync(CancellationToken ct);
        Task<object> ResolveQrAsync(string payload, CancellationToken ct);

        Task<ArtifactDto> UpsertArtifactAsync(string id, ArtifactUpsertRequest r, CancellationToken ct);
        Task DeleteArtifactAsync(string id, CancellationToken ct);
        Task SetLocationAsync(string id, LocationRequest r, CancellationToken ct);
        Task SetTranscriptAsync(string id, string language, string transcript, CancellationToken ct);
        Task<UploadResult> UploadAsync(string id, string kind, IFormFile file, CancellationToken ct);
        Task UpsertCategoryAsync(string id, CategoryUpsertRequest r, CancellationToken ct);
        Task UpsertFloorAsync(string id, FloorUpsertRequest r, CancellationToken ct);
        Task DeleteFloorAsync(string id, CancellationToken ct);
        Task UpsertHallAsync(string id, HallUpsertRequest r, CancellationToken ct);
        Task DeleteHallAsync(string id, CancellationToken ct);
        Task UpsertConnectionAsync(ConnectionUpsertRequest r, CancellationToken ct);
        Task DeleteConnectionAsync(string from, string to, CancellationToken ct);
        Task<IReadOnlyList<NotificationDto>> AllNotificationsAsync(CancellationToken ct);
        Task<NotificationDto> UpsertNotificationAsync(Guid? id, NotificationUpsertRequest r, string staffId, CancellationToken ct);
        Task DeleteNotificationAsync(Guid id, CancellationToken ct);
    }

    public class CatalogService(AppDbContext db, IFileStorage files, TimeProvider clock) : ICatalogService
    {
        private static readonly string[] ConnectionTypes = ["walkway", "stairs", "elevator", "ramp", "escalator"];
        private static readonly string[] NotificationKinds = ["announcement", "exhibition", "closure", "event"];

        public static ArtifactDto ToDto(Artifact a) => new(
            a.Id, a.NameEn, a.NameAr, a.CategoryId, a.PeriodEn, a.PeriodAr, a.SummaryEn, a.SummaryAr,
            a.DescriptionEn, a.DescriptionAr, a.DiscoveryEn, a.DiscoveryAr, a.LocationEn, a.LocationAr,
            a.ImageUrl, a.ModelUrl, a.SourceUrl, a.VerificationStatus, a.IsDemo, a.QrCode, a.Featured, a.SortOrder,
            a.HallId, a.LocationVerified,
            a.AudioGuides.OrderBy(g => g.Language).Select(g => new AudioGuideDto(g.Language, g.AudioUrl, g.Transcript, g.Verified, g.DurationSeconds)).ToList());

        private static NotificationDto ToDto(Notification n) =>
            new(n.Id, n.TitleEn, n.TitleAr, n.BodyEn, n.BodyAr, n.Kind, n.ArtifactId, n.PublishedAt, n.ExpiresAt);

        // ---- Public -------------------------------------------------------------------------

        public async Task<CatalogDto> CatalogAsync(CancellationToken ct)
        {
            var categories = await db.Categories.AsNoTracking().OrderBy(c => c.SortOrder).ThenBy(c => c.Id)
                .Select(c => new CategoryDto(c.Id, c.NameEn, c.NameAr, c.DescriptionEn, c.DescriptionAr, c.SortOrder)).ToListAsync(ct);
            var artifacts = await db.Artifacts.AsNoTracking().Include(a => a.AudioGuides)
                .OrderBy(a => a.SortOrder).ThenBy(a => a.Id).ToListAsync(ct);
            return new CatalogDto(categories, artifacts.Select(ToDto).ToList(), clock.GetUtcNow());
        }

        public async Task<MapDto> MapAsync(CancellationToken ct) => new(
            await db.Floors.AsNoTracking().OrderBy(f => f.SortOrder)
                .Select(f => new FloorDto(f.Id, f.NameEn, f.NameAr, f.SortOrder, f.Verified, f.PlanWidthM, f.PlanHeightM)).ToListAsync(ct),
            await db.Halls.AsNoTracking().OrderBy(h => h.Id)
                .Select(h => new HallDto(h.Id, h.FloorId, h.NameEn, h.NameAr, h.DescriptionEn, h.DescriptionAr, h.Verified, h.XM, h.YM, h.WidthM, h.HeightM, h.WheelchairAccessible, h.QrCode)).ToListAsync(ct),
            await db.HallConnections.AsNoTracking()
                .Select(c => new HallConnectionDto(c.FromHallId, c.ToHallId, c.DistanceM, c.ConnectionType, c.WheelchairAccessible, c.Bidirectional, c.Verified)).ToListAsync(ct));

        public async Task<IReadOnlyList<NotificationDto>> PublishedNotificationsAsync(CancellationToken ct)
        {
            var now = clock.GetUtcNow();
            var rows = await db.Notifications.AsNoTracking()
                .Where(n => n.PublishedAt != null && n.PublishedAt <= now && (n.ExpiresAt == null || n.ExpiresAt > now))
                .OrderByDescending(n => n.PublishedAt).Take(50).ToListAsync(ct);
            return rows.Select(ToDto).ToList();
        }

        public async Task<object> ResolveQrAsync(string payload, CancellationToken ct)
        {
            var target = QrPayload.Parse(payload) ?? throw new ApiException(422, "unrecognized");
            switch (target)
            {
                case HallQr(var hallId):
                    var hall = await db.Halls.AsNoTracking().FirstOrDefaultAsync(h => h.Id == hallId, ct) ?? throw ApiException.NotFound();
                    return new { Status = "found", Kind = "hall", Hall = new { hall.Id, hall.FloorId, hall.NameEn, hall.NameAr, hall.Verified } };
                case ArtifactQr(var artifactId):
                    var a = await db.Artifacts.AsNoTracking().FirstOrDefaultAsync(x => x.Id == artifactId, ct) ?? throw ApiException.NotFound();
                    return new { Status = "found", Kind = "artifact", Artifact = new { a.Id, a.NameEn, a.NameAr } };
                case LabelQr(var code):
                    var byLabel = await db.Artifacts.AsNoTracking().FirstOrDefaultAsync(x => x.QrCode == code, ct);
                    if (byLabel is not null) return new { Status = "found", Kind = "artifact", Artifact = new { byLabel.Id, byLabel.NameEn, byLabel.NameAr } };
                    var hallByLabel = await db.Halls.AsNoTracking().FirstOrDefaultAsync(h => h.QrCode == code, ct) ?? throw ApiException.NotFound();
                    return new { Status = "found", Kind = "hall", Hall = new { hallByLabel.Id, hallByLabel.FloorId, hallByLabel.NameEn, hallByLabel.NameAr, hallByLabel.Verified } };
                default:
                    throw new ApiException(422, "unrecognized");
            }
        }

        // ---- Admin: artifacts ------------------------------------------------------------------

        private static void RequireSlug(string id)
        {
            if (!QrPayload.IsValidId(id)) throw ApiException.BadRequest("invalid_id");
        }

        private static string? NormalizeLabel(string? code)
        {
            if (string.IsNullOrWhiteSpace(code)) return null;
            var upper = code.Trim().ToUpperInvariant();
            if (upper.StartsWith("EMSG:", StringComparison.Ordinal)) upper = upper[5..];
            if (upper.Length is < 3 or > 40 || upper.Any(c => !(char.IsAsciiLetterOrDigit(c) || c == '-'))) throw ApiException.BadRequest("invalid_qr_code");
            return upper;
        }

        private static string? HttpsOrNull(string? url)
        {
            if (string.IsNullOrWhiteSpace(url)) return null;
            return Uri.TryCreate(url.Trim(), UriKind.Absolute, out var u) && u.Scheme == Uri.UriSchemeHttps ? u.ToString() : throw ApiException.BadRequest("invalid_source_url");
        }

        public async Task<ArtifactDto> UpsertArtifactAsync(string id, ArtifactUpsertRequest r, CancellationToken ct)
        {
            RequireSlug(id);
            if (!await db.Categories.AnyAsync(c => c.Id == r.CategoryId, ct)) throw ApiException.BadRequest("unknown_category");
            var qr = NormalizeLabel(r.QrCode);
            if (qr is not null && await db.Artifacts.AnyAsync(a => a.QrCode == qr && a.Id != id, ct)) throw ApiException.Conflict("qr_code_in_use");

            var now = clock.GetUtcNow();
            var a = await db.Artifacts.Include(x => x.AudioGuides).FirstOrDefaultAsync(x => x.Id == id, ct);
            if (a is null)
            {
                a = new Artifact { Id = id, CreatedAt = now };
                db.Artifacts.Add(a);
            }
            a.NameEn = r.NameEn.Trim();
            a.NameAr = r.NameAr.Trim();
            a.CategoryId = r.CategoryId;
            a.PeriodEn = r.PeriodEn.Trim();
            a.PeriodAr = r.PeriodAr.Trim();
            a.SummaryEn = r.SummaryEn.Trim();
            a.SummaryAr = r.SummaryAr.Trim();
            a.DescriptionEn = r.DescriptionEn.Trim();
            a.DescriptionAr = r.DescriptionAr.Trim();
            a.DiscoveryEn = string.IsNullOrWhiteSpace(r.DiscoveryEn) ? "Not verified" : r.DiscoveryEn.Trim();
            a.DiscoveryAr = string.IsNullOrWhiteSpace(r.DiscoveryAr) ? "غير موثق" : r.DiscoveryAr.Trim();
            a.LocationEn = string.IsNullOrWhiteSpace(r.LocationEn) ? "Not verified" : r.LocationEn.Trim();
            a.LocationAr = string.IsNullOrWhiteSpace(r.LocationAr) ? "غير موثق" : r.LocationAr.Trim();
            a.SourceUrl = HttpsOrNull(r.SourceUrl);
            a.QrCode = qr;
            a.SortOrder = r.SortOrder;
            a.VerificationStatus = r.VerificationStatus;
            a.IsDemo = r.VerificationStatus != VerificationStatus.Verified;
            a.Featured = r.Featured;
            a.UpdatedAt = now;
            await db.SaveChangesAsync(ct);
            return ToDto(a);
        }

        public async Task DeleteArtifactAsync(string id, CancellationToken ct)
        {
            var a = await db.Artifacts.Include(x => x.AudioGuides).FirstOrDefaultAsync(x => x.Id == id, ct) ?? throw ApiException.NotFound();
            var paths = new List<string?> { a.ImageUrl, a.ModelUrl };
            paths.AddRange(a.AudioGuides.Select(g => g.AudioUrl));
            db.Artifacts.Remove(a);
            await db.SaveChangesAsync(ct);
            foreach (var p in paths) files.TryDelete(p);
        }

        public async Task SetLocationAsync(string id, LocationRequest r, CancellationToken ct)
        {
            var a = await db.Artifacts.FirstOrDefaultAsync(x => x.Id == id, ct) ?? throw ApiException.NotFound();
            if (r.HallId is not null && !await db.Halls.AnyAsync(h => h.Id == r.HallId, ct)) throw ApiException.BadRequest("unknown_hall");
            a.HallId = r.HallId;
            a.LocationVerified = r.HallId is not null && r.Verified;
            a.UpdatedAt = clock.GetUtcNow();
            await db.SaveChangesAsync(ct);
        }

        private async Task<AudioGuide> GuideAsync(string artifactId, string language, CancellationToken ct)
        {
            if (language is not ("ar" or "en")) throw ApiException.BadRequest("invalid_language");
            if (!await db.Artifacts.AnyAsync(a => a.Id == artifactId, ct)) throw ApiException.NotFound();
            var guide = await db.AudioGuides.FirstOrDefaultAsync(g => g.ArtifactId == artifactId && g.Language == language, ct);
            if (guide is null)
            {
                guide = new AudioGuide { Id = Guid.NewGuid(), ArtifactId = artifactId, Language = language };
                db.AudioGuides.Add(guide);
            }
            return guide;
        }

        public async Task SetTranscriptAsync(string id, string language, string transcript, CancellationToken ct)
        {
            var guide = await GuideAsync(id, language, ct);
            guide.Transcript = transcript.Trim();
            await db.SaveChangesAsync(ct);
        }

        public async Task<UploadResult> UploadAsync(string id, string kind, IFormFile file, CancellationToken ct)
        {
            var a = await db.Artifacts.FirstOrDefaultAsync(x => x.Id == id, ct) ?? throw ApiException.NotFound();
            string url;
            switch (kind)
            {
                case "image":
                    url = await files.SaveAsync(file, UploadKind.Image, ct);
                    files.TryDelete(a.ImageUrl);
                    a.ImageUrl = url;
                    break;
                case "model":
                    url = await files.SaveAsync(file, UploadKind.Model, ct);
                    files.TryDelete(a.ModelUrl);
                    a.ModelUrl = url;
                    break;
                case "audio_ar":
                case "audio_en":
                    var guide = await GuideAsync(id, kind[^2..], ct);
                    url = await files.SaveAsync(file, UploadKind.Audio, ct);
                    files.TryDelete(guide.AudioUrl);
                    guide.AudioUrl = url;
                    break;
                default:
                    throw ApiException.BadRequest("invalid_upload_kind");
            }
            a.UpdatedAt = clock.GetUtcNow();
            await db.SaveChangesAsync(ct);
            return new UploadResult(url);
        }

        public async Task UpsertCategoryAsync(string id, CategoryUpsertRequest r, CancellationToken ct)
        {
            RequireSlug(id);
            var c = await db.Categories.FirstOrDefaultAsync(x => x.Id == id, ct);
            if (c is null)
            {
                c = new Category { Id = id };
                db.Categories.Add(c);
            }
            c.NameEn = r.NameEn.Trim();
            c.NameAr = r.NameAr.Trim();
            c.DescriptionEn = r.DescriptionEn?.Trim() ?? "";
            c.DescriptionAr = r.DescriptionAr?.Trim() ?? "";
            if (r.SortOrder is { } order) c.SortOrder = order;
            await db.SaveChangesAsync(ct);
        }

        // ---- Admin: map ------------------------------------------------------------------------

        public async Task UpsertFloorAsync(string id, FloorUpsertRequest r, CancellationToken ct)
        {
            RequireSlug(id);
            if (r.PlanWidthM is <= 0 || r.PlanHeightM is <= 0) throw ApiException.BadRequest("invalid_plan_size");
            var f = await db.Floors.FirstOrDefaultAsync(x => x.Id == id, ct);
            if (f is null)
            {
                f = new Floor { Id = id };
                db.Floors.Add(f);
            }
            f.NameEn = r.NameEn.Trim();
            f.NameAr = r.NameAr.Trim();
            f.SortOrder = r.SortOrder;
            f.Verified = r.Verified;
            f.PlanWidthM = r.PlanWidthM;
            f.PlanHeightM = r.PlanHeightM;
            await db.SaveChangesAsync(ct);
        }

        public async Task DeleteFloorAsync(string id, CancellationToken ct)
        {
            var f = await db.Floors.FirstOrDefaultAsync(x => x.Id == id, ct) ?? throw ApiException.NotFound();
            db.Floors.Remove(f);
            await db.SaveChangesAsync(ct);
        }

        public async Task UpsertHallAsync(string id, HallUpsertRequest r, CancellationToken ct)
        {
            RequireSlug(id);
            if (r.FloorId is not null && !await db.Floors.AnyAsync(f => f.Id == r.FloorId, ct)) throw ApiException.BadRequest("unknown_floor");
            var rect = new[] { r.XM, r.YM, r.WidthM, r.HeightM };
            if (rect.Any(v => v is not null) && (rect.Any(v => v is null) || r.WidthM <= 0 || r.HeightM <= 0 || r.XM < 0 || r.YM < 0))
                throw ApiException.BadRequest("invalid_coordinates");
            var qr = NormalizeLabel(r.QrCode);
            if (qr is not null && await db.Halls.AnyAsync(h => h.QrCode == qr && h.Id != id, ct)) throw ApiException.Conflict("qr_code_in_use");
            var h = await db.Halls.FirstOrDefaultAsync(x => x.Id == id, ct);
            if (h is null)
            {
                h = new Hall { Id = id };
                db.Halls.Add(h);
            }
            h.FloorId = r.FloorId;
            h.NameEn = r.NameEn.Trim();
            h.NameAr = r.NameAr.Trim();
            h.DescriptionEn = r.DescriptionEn?.Trim() ?? "";
            h.DescriptionAr = r.DescriptionAr?.Trim() ?? "";
            h.Verified = r.Verified;
            (h.XM, h.YM, h.WidthM, h.HeightM) = (r.XM, r.YM, r.WidthM, r.HeightM);
            h.WheelchairAccessible = r.WheelchairAccessible;
            h.QrCode = qr;
            await db.SaveChangesAsync(ct);
        }

        public async Task DeleteHallAsync(string id, CancellationToken ct)
        {
            var h = await db.Halls.FirstOrDefaultAsync(x => x.Id == id, ct) ?? throw ApiException.NotFound();
            await db.HallConnections.Where(c => c.FromHallId == id || c.ToHallId == id).ExecuteDeleteAsync(ct);
            db.Halls.Remove(h);
            await db.SaveChangesAsync(ct);
        }

        public async Task UpsertConnectionAsync(ConnectionUpsertRequest r, CancellationToken ct)
        {
            if (r.FromHallId == r.ToHallId) throw ApiException.BadRequest("same_hall");
            if (!ConnectionTypes.Contains(r.ConnectionType)) throw ApiException.BadRequest("invalid_connection_type");
            if (r.DistanceM is <= 0) throw ApiException.BadRequest("invalid_distance");
            var known = await db.Halls.CountAsync(h => h.Id == r.FromHallId || h.Id == r.ToHallId, ct);
            if (known != 2) throw ApiException.BadRequest("unknown_hall");
            var c = await db.HallConnections.FirstOrDefaultAsync(x => x.FromHallId == r.FromHallId && x.ToHallId == r.ToHallId, ct);
            if (c is null)
            {
                c = new HallConnection { Id = Guid.NewGuid(), FromHallId = r.FromHallId, ToHallId = r.ToHallId };
                db.HallConnections.Add(c);
            }
            c.DistanceM = r.DistanceM;
            c.ConnectionType = r.ConnectionType;
            c.WheelchairAccessible = r.WheelchairAccessible;
            c.Bidirectional = r.Bidirectional;
            c.Verified = r.Verified;
            await db.SaveChangesAsync(ct);
        }

        public async Task DeleteConnectionAsync(string from, string to, CancellationToken ct)
        {
            var removed = await db.HallConnections.Where(c => c.FromHallId == from && c.ToHallId == to).ExecuteDeleteAsync(ct);
            if (removed == 0) throw ApiException.NotFound();
        }

        // ---- Admin: notifications -----------------------------------------------------------------

        public async Task<IReadOnlyList<NotificationDto>> AllNotificationsAsync(CancellationToken ct) =>
            (await db.Notifications.AsNoTracking().OrderByDescending(n => n.CreatedAt).Take(200).ToListAsync(ct)).Select(ToDto).ToList();

        public async Task<NotificationDto> UpsertNotificationAsync(Guid? id, NotificationUpsertRequest r, string staffId, CancellationToken ct)
        {
            if (!NotificationKinds.Contains(r.Kind)) throw ApiException.BadRequest("invalid_kind");
            if (r.ExpiresAt is not null && r.PublishedAt is not null && r.ExpiresAt <= r.PublishedAt) throw ApiException.BadRequest("invalid_dates");
            if (r.ArtifactId is not null && !await db.Artifacts.AnyAsync(a => a.Id == r.ArtifactId, ct)) throw ApiException.BadRequest("unknown_artifact");
            Notification? n = null;
            if (id is { } existing) n = await db.Notifications.FirstOrDefaultAsync(x => x.Id == existing, ct) ?? throw ApiException.NotFound();
            if (n is null)
            {
                n = new Notification { Id = Guid.NewGuid(), CreatedAt = clock.GetUtcNow(), CreatedById = staffId };
                db.Notifications.Add(n);
            }
            n.TitleEn = r.TitleEn.Trim();
            n.TitleAr = r.TitleAr.Trim();
            n.BodyEn = r.BodyEn?.Trim() ?? "";
            n.BodyAr = r.BodyAr?.Trim() ?? "";
            n.Kind = r.Kind;
            n.ArtifactId = r.ArtifactId;
            n.PublishedAt = r.PublishedAt;
            n.ExpiresAt = r.ExpiresAt;
            await db.SaveChangesAsync(ct);
            return ToDto(n);
        }

        public async Task DeleteNotificationAsync(Guid id, CancellationToken ct)
        {
            var removed = await db.Notifications.Where(n => n.Id == id).ExecuteDeleteAsync(ct);
            if (removed == 0) throw ApiException.NotFound();
        }
    }
}
