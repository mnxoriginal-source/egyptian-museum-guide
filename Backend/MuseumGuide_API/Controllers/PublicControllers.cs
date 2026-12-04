using MuseumGuide_API.DTOs;
using MuseumGuide_API.Infrastructure;
using MuseumGuide_API.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace MuseumGuide_API.Controllers
{
    public static class Policies
    {
        public const string Visitor = "Visitor";
        public const string Staff = "Staff";
        public const string Admin = "Admin";
    }

    /// <summary>Visitor entry: redeem a staff-issued code, check or end the visit.</summary>
    [ApiController]
    [Route("api/access")]
    [AllowAnonymous]
    public class AccessController(IAccessService access) : ControllerBase
    {
        /// <summary>Redeems a visit code. Returns the session token once.</summary>
        [HttpPost("redeem")]
        [EnableRateLimiting(RateLimits.Redeem)]
        public async Task<IActionResult> Redeem([FromBody] RedeemRequest request, CancellationToken ct)
        {
            var r = await access.RedeemAsync(request.Code, HttpContext.Connection.RemoteIpAddress?.ToString(), ct);
            return r.Status switch
            {
                "authorized" => Ok(new { r.Status, r.SessionToken, r.SessionId, r.ExpiresAt }),
                "invalid" => BadRequest(new { r.Status }),
                _ => Conflict(new { r.Status }),
            };
        }

        /// <summary>Checks the visit token sent in X-Museum-Session.</summary>
        [HttpGet("session")]
        public async Task<IActionResult> Session(CancellationToken ct)
        {
            var r = await access.ValidateAsync(Request.Headers[VisitSessionAuthHandler.Header].ToString(), ct);
            return r.Status == "active" ? Ok(new { r.Status, r.SessionId, r.ExpiresAt }) : Unauthorized(new { r.Status });
        }

        /// <summary>Ends the visit on this device.</summary>
        [HttpPost("end")]
        public async Task<IActionResult> End(CancellationToken ct)
        {
            await access.EndAsync(Request.Headers[VisitSessionAuthHandler.Header].ToString(), ct);
            return Ok(new { Status = "ended" });
        }
    }

    /// <summary>Public catalog data (also cached by the app for offline use).</summary>
    [ApiController]
    [Route("api")]
    [AllowAnonymous]
    public class CatalogController(ICatalogService catalog) : ControllerBase
    {
        [HttpGet("catalog")]
        public Task<CatalogDto> Catalog(CancellationToken ct) => catalog.CatalogAsync(ct);

        [HttpGet("map")]
        public Task<MapDto> Map(CancellationToken ct) => catalog.MapAsync(ct);

        [HttpGet("notifications")]
        public Task<IReadOnlyList<NotificationDto>> Notifications(CancellationToken ct) => catalog.PublishedNotificationsAsync(ct);
    }

    /// <summary>Endpoints that need an active museum visit (X-Museum-Session header).</summary>
    [ApiController]
    [Route("api")]
    [Authorize(Policy = Policies.Visitor)]
    public class VisitorController(IVisitorDataService data, ICatalogService catalog, ICompanionService companion, IDonationService donations) : ControllerBase
    {
        private Guid Session => User.VisitSessionId();

        [HttpGet("me/favorites")]
        public Task<IdListDto> Favorites(CancellationToken ct) => data.FavoritesAsync(Session, ct);

        [HttpPut("me/favorites/{artifactId}")]
        public async Task<IActionResult> AddFavorite(string artifactId, CancellationToken ct)
        {
            await data.SetFavoriteAsync(Session, artifactId, true, ct);
            return NoContent();
        }

        [HttpDelete("me/favorites/{artifactId}")]
        public async Task<IActionResult> RemoveFavorite(string artifactId, CancellationToken ct)
        {
            await data.SetFavoriteAsync(Session, artifactId, false, ct);
            return NoContent();
        }

        [HttpGet("me/progress")]
        public Task<IdListDto> Progress(CancellationToken ct) => data.ProgressAsync(Session, ct);

        [HttpPut("me/progress/{artifactId}")]
        public async Task<IActionResult> MarkVisited(string artifactId, CancellationToken ct)
        {
            await data.MarkVisitedAsync(Session, artifactId, ct);
            return NoContent();
        }

        [HttpPut("me/journeys/{id:guid}")]
        public async Task<IActionResult> SaveJourney(Guid id, [FromBody] JourneyDto journey, CancellationToken ct)
        {
            await data.SaveJourneyAsync(Session, id, journey, ct);
            return NoContent();
        }

        [HttpPost("qr/resolve")]
        public Task<object> ResolveQr([FromBody] QrResolveRequest request, CancellationToken ct) => catalog.ResolveQrAsync(request.Payload, ct);

        [HttpPost("companion/ask")]
        [EnableRateLimiting(RateLimits.Companion)]
        public Task<CompanionResponse> Ask([FromBody] CompanionRequest request, CancellationToken ct) => companion.AskAsync(request, ct);

        [HttpPost("donations")]
        public Task<DonationStartDto> Donate([FromBody] DonationRequest request, CancellationToken ct) => donations.InitiateAsync(Session, request, ct);

        [HttpGet("donations")]
        public async Task<object> History(CancellationToken ct) => new { Donations = await donations.HistoryAsync(Session, ct) };

        [HttpGet("donations/{id:guid}")]
        public async Task<object> DonationStatus(Guid id, CancellationToken ct) => new { Donation = await donations.StatusAsync(Session, id, ct) };
    }

    /// <summary>Payment provider webhook. Authenticated by HMAC signature, not by a login.</summary>
    [ApiController]
    [Route("api/donations/paymob")]
    [AllowAnonymous]
    public class PaymobCallbackController(IDonationService donations) : ControllerBase
    {
        [HttpPost("callback")]
        public async Task<object> Callback([FromBody] System.Text.Json.JsonElement body, [FromQuery] string? hmac, CancellationToken ct) =>
            new { Status = await donations.HandlePaymobCallbackAsync(body, hmac, ct) };
    }

    /// <summary>Staff sign-in. Visitors never sign in; they use visit codes.</summary>
    [ApiController]
    [Route("api/auth")]
    public class AuthController(IStaffAuthService auth) : ControllerBase
    {
        [HttpPost("login")]
        [AllowAnonymous]
        [EnableRateLimiting(RateLimits.Login)]
        public Task<LoginResponse> Login([FromBody] LoginRequest request, CancellationToken ct) => auth.LoginAsync(request, ct);

        [HttpGet("me")]
        [Authorize(Policy = Policies.Staff)]
        public Task<StaffUserDto> Me(CancellationToken ct) => auth.MeAsync(User.UserId(), ct);
    }
}
