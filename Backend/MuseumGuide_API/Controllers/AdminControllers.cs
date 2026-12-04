using MuseumGuide_API.DTOs;
using MuseumGuide_API.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace MuseumGuide_API.Controllers
{
    /// <summary>Staff (admins and staff): visit codes, activity, statistics, donations, announcements.</summary>
    [ApiController]
    [Route("api/admin")]
    [Authorize(Policy = Policies.Staff)]
    public class StaffController(IAccessService access, IDonationService donations, ICatalogService catalog) : ControllerBase
    {
        [HttpGet("stats")]
        public Task<object> Stats(CancellationToken ct) => access.StatsAsync(ct);

        [HttpPost("codes")]
        public Task<object> GenerateCodes([FromBody] GenerateCodesRequest request, CancellationToken ct) =>
            access.GenerateCodesAsync(request, User.UserId(), ct);

        [HttpGet("codes")]
        public Task<object> Codes([FromQuery] int limit = 200, CancellationToken ct = default) => access.ListCodesAsync(limit, ct);

        [HttpPost("codes/{id:guid}/revoke")]
        public async Task<IActionResult> RevokeCode(Guid id, CancellationToken ct)
        {
            await access.RevokeCodeAsync(id, User.UserId(), ct);
            return Ok(new { Status = "revoked" });
        }

        [HttpPost("sessions/{id:guid}/revoke")]
        public async Task<IActionResult> RevokeSession(Guid id, CancellationToken ct)
        {
            await access.RevokeSessionAsync(id, User.UserId(), ct);
            return Ok(new { Status = "revoked" });
        }

        [HttpGet("activity")]
        public Task<object> Activity([FromQuery] int limit = 200, CancellationToken ct = default) => access.ActivityAsync(limit, ct);

        [HttpGet("donations")]
        public Task<IReadOnlyList<object>> Donations(CancellationToken ct) => donations.AllAsync(ct);

        [HttpGet("notifications")]
        public Task<IReadOnlyList<NotificationDto>> Notifications(CancellationToken ct) => catalog.AllNotificationsAsync(ct);

        [HttpPost("notifications")]
        public Task<NotificationDto> CreateNotification([FromBody] NotificationUpsertRequest r, CancellationToken ct) =>
            catalog.UpsertNotificationAsync(null, r, User.UserId(), ct);

        [HttpPut("notifications/{id:guid}")]
        public Task<NotificationDto> UpdateNotification(Guid id, [FromBody] NotificationUpsertRequest r, CancellationToken ct) =>
            catalog.UpsertNotificationAsync(id, r, User.UserId(), ct);

        [HttpDelete("notifications/{id:guid}")]
        public async Task<IActionResult> DeleteNotification(Guid id, CancellationToken ct)
        {
            await catalog.DeleteNotificationAsync(id, ct);
            return NoContent();
        }
    }

    /// <summary>Admins only: museum content, map and staff accounts.</summary>
    [ApiController]
    [Route("api/admin")]
    [Authorize(Policy = Policies.Admin)]
    public class ContentAdminController(ICatalogService catalog, IStaffService staff) : ControllerBase
    {
        [HttpPut("artifacts/{id}")]
        public Task<ArtifactDto> UpsertArtifact(string id, [FromBody] ArtifactUpsertRequest r, CancellationToken ct) => catalog.UpsertArtifactAsync(id, r, ct);

        [HttpDelete("artifacts/{id}")]
        public async Task<IActionResult> DeleteArtifact(string id, CancellationToken ct)
        {
            await catalog.DeleteArtifactAsync(id, ct);
            return NoContent();
        }

        [HttpPut("artifacts/{id}/location")]
        public async Task<IActionResult> SetLocation(string id, [FromBody] LocationRequest r, CancellationToken ct)
        {
            await catalog.SetLocationAsync(id, r, ct);
            return NoContent();
        }

        [HttpPut("artifacts/{id}/transcripts/{language}")]
        public async Task<IActionResult> SetTranscript(string id, string language, [FromBody] TranscriptRequest r, CancellationToken ct)
        {
            await catalog.SetTranscriptAsync(id, language, r.Transcript, ct);
            return NoContent();
        }

        /// <summary>Uploads an image, an Arabic/English narration or a GLB model (kind = image | audio_ar | audio_en | model).</summary>
        [HttpPost("artifacts/{id}/files/{kind}")]
        [RequestSizeLimit(55 * 1024 * 1024)]
        [RequestFormLimits(MultipartBodyLengthLimit = 55 * 1024 * 1024)]
        public Task<UploadResult> Upload(string id, string kind, IFormFile file, CancellationToken ct) => catalog.UploadAsync(id, kind, file, ct);

        [HttpPut("categories/{id}")]
        public async Task<IActionResult> UpsertCategory(string id, [FromBody] CategoryUpsertRequest r, CancellationToken ct)
        {
            await catalog.UpsertCategoryAsync(id, r, ct);
            return NoContent();
        }

        [HttpPut("floors/{id}")]
        public async Task<IActionResult> UpsertFloor(string id, [FromBody] FloorUpsertRequest r, CancellationToken ct)
        {
            await catalog.UpsertFloorAsync(id, r, ct);
            return NoContent();
        }

        [HttpDelete("floors/{id}")]
        public async Task<IActionResult> DeleteFloor(string id, CancellationToken ct)
        {
            await catalog.DeleteFloorAsync(id, ct);
            return NoContent();
        }

        [HttpPut("halls/{id}")]
        public async Task<IActionResult> UpsertHall(string id, [FromBody] HallUpsertRequest r, CancellationToken ct)
        {
            await catalog.UpsertHallAsync(id, r, ct);
            return NoContent();
        }

        [HttpDelete("halls/{id}")]
        public async Task<IActionResult> DeleteHall(string id, CancellationToken ct)
        {
            await catalog.DeleteHallAsync(id, ct);
            return NoContent();
        }

        [HttpPut("connections")]
        public async Task<IActionResult> UpsertConnection([FromBody] ConnectionUpsertRequest r, CancellationToken ct)
        {
            await catalog.UpsertConnectionAsync(r, ct);
            return NoContent();
        }

        [HttpDelete("connections/{from}/{to}")]
        public async Task<IActionResult> DeleteConnection(string from, string to, CancellationToken ct)
        {
            await catalog.DeleteConnectionAsync(from, to, ct);
            return NoContent();
        }

        [HttpGet("staff")]
        public Task<object> Staff(CancellationToken ct) => staff.ListAsync(ct);

        /// <summary>Creates a staff account (or grants a role to an existing one).</summary>
        [HttpPost("staff")]
        public Task<object> CreateStaff([FromBody] CreateStaffRequest r, CancellationToken ct) => staff.CreateOrGrantAsync(r, ct);

        [HttpDelete("staff/{userId}/roles/{role}")]
        public async Task<IActionResult> RevokeRole(string userId, string role, CancellationToken ct)
        {
            await staff.RevokeRoleAsync(userId, role, User.UserId(), ct);
            return NoContent();
        }
    }
}
