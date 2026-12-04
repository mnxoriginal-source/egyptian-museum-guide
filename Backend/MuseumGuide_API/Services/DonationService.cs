using System.Net.Http.Headers;
using System.Text.Json;
using MuseumGuide_API.Data;
using MuseumGuide_API.DTOs;
using MuseumGuide_API.Infrastructure;
using MuseumGuide_API.Models;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace MuseumGuide_API.Services
{
    public interface IDonationService
    {
        Task<DonationStartDto> InitiateAsync(Guid session, DonationRequest r, CancellationToken ct);
        Task<DonationDto> StatusAsync(Guid session, Guid id, CancellationToken ct);
        Task<IReadOnlyList<DonationDto>> HistoryAsync(Guid session, CancellationToken ct);
        Task<string> HandlePaymobCallbackAsync(JsonElement body, string? hmac, CancellationToken ct);
        Task<IReadOnlyList<object>> AllAsync(CancellationToken ct);
    }

    /// <summary>
    /// Donations. Only the payment provider's signed callback can mark a donation confirmed.
    /// Without Paymob keys the service runs in SANDBOX mode: records stay pending, are flagged
    /// is_sandbox and no money moves. It never fabricates a confirmed payment.
    /// </summary>
    public class DonationService(AppDbContext db, IOptions<PaymobOptions> paymob, IHttpClientFactory http, TimeProvider clock, ILogger<DonationService> logger) : IDonationService
    {
        public static readonly string[] Purposes = ["heritage_preservation", "education", "conservation"];

        private static DonationDto ToDto(Donation d) =>
            new(d.Id, d.AmountEgp, d.Currency, d.Purpose, d.PaymentStatus, d.IsSandbox, d.ConfirmedAt, d.CreatedAt);

        public async Task<DonationStartDto> InitiateAsync(Guid session, DonationRequest r, CancellationToken ct)
        {
            if (!Purposes.Contains(r.Purpose) || r.AmountEgp is < 1 or > 1_000_000) throw ApiException.BadRequest("invalid_donation");
            var config = paymob.Value;
            var now = clock.GetUtcNow();
            var donation = new Donation
            {
                Id = Guid.NewGuid(), VisitSessionId = session, AmountEgp = r.AmountEgp, Purpose = r.Purpose,
                IsSandbox = !config.IsConfigured, Provider = config.IsConfigured ? "paymob" : "sandbox",
                CreatedAt = now, UpdatedAt = now,
            };
            db.Donations.Add(donation);
            await db.SaveChangesAsync(ct);
            if (!config.IsConfigured) return new DonationStartDto("sandbox", ToDto(donation), null);

            var client = http.CreateClient("paymob");
            using var request = new HttpRequestMessage(HttpMethod.Post, config.IntentionUrl)
            {
                Content = JsonContent.Create(new
                {
                    amount = r.AmountEgp * 100,
                    currency = "EGP",
                    payment_methods = new[] { config.IntegrationId },
                    items = new[] { new { name = "Donation: " + r.Purpose, amount = r.AmountEgp * 100, quantity = 1 } },
                    billing_data = new { email = "visitor@example.invalid", first_name = "Museum", last_name = "Visitor", phone_number = "NA" },
                    special_reference = donation.Id.ToString(),
                }),
            };
            request.Headers.Authorization = new AuthenticationHeaderValue("Token", config.SecretKey);
            using var response = await client.SendAsync(request, ct);
            if (!response.IsSuccessStatusCode)
            {
                logger.LogError("Paymob intention failed with {Status}", (int)response.StatusCode);
                donation.PaymentStatus = DonationStatus.Failed;
                donation.FailureReason = "provider_unavailable";
                await db.SaveChangesAsync(ct);
                throw new ApiException(502, "payment_provider_unavailable");
            }
            using var doc = JsonDocument.Parse(await response.Content.ReadAsStringAsync(ct));
            var secret = doc.RootElement.GetProperty("client_secret").GetString();
            donation.ProviderReference = doc.RootElement.GetProperty("id").ToString();
            donation.CheckoutUrl = $"{config.CheckoutUrl}?publicKey={Uri.EscapeDataString(config.PublicKey)}&clientSecret={Uri.EscapeDataString(secret ?? "")}";
            await db.SaveChangesAsync(ct);
            return new DonationStartDto("live", ToDto(donation), donation.CheckoutUrl);
        }

        public async Task<DonationDto> StatusAsync(Guid session, Guid id, CancellationToken ct) =>
            ToDto(await db.Donations.AsNoTracking().FirstOrDefaultAsync(d => d.Id == id && d.VisitSessionId == session, ct) ?? throw ApiException.NotFound());

        public async Task<IReadOnlyList<DonationDto>> HistoryAsync(Guid session, CancellationToken ct) =>
            (await db.Donations.AsNoTracking().Where(d => d.VisitSessionId == session).OrderByDescending(d => d.CreatedAt).Take(50).ToListAsync(ct)).Select(ToDto).ToList();

        public async Task<string> HandlePaymobCallbackAsync(JsonElement body, string? hmac, CancellationToken ct)
        {
            var config = paymob.Value;
            if (!config.IsConfigured) throw ApiException.NotFound();
            if (body.ValueKind != JsonValueKind.Object || !body.TryGetProperty("obj", out var obj) || obj.ValueKind != JsonValueKind.Object)
                throw ApiException.BadRequest("invalid_body");
            if (!Paymob.SignatureMatches(config.HmacSecret, Paymob.HmacMessage(obj), hmac)) throw new ApiException(401, "invalid_signature");

            string? donationRef = null;
            if (obj.TryGetProperty("order", out var order) && order.ValueKind == JsonValueKind.Object && order.TryGetProperty("merchant_order_id", out var moid))
                donationRef = moid.ToString();
            if (donationRef is null && obj.TryGetProperty("special_reference", out var sref)) donationRef = sref.ToString();
            if (!Guid.TryParse(donationRef, out var donationId)) throw ApiException.NotFound();

            var donation = await db.Donations.FirstOrDefaultAsync(d => d.Id == donationId, ct) ?? throw ApiException.NotFound();
            if (donation.PaymentStatus == DonationStatus.Confirmed) return "already_confirmed";

            bool Flag(string name) => obj.TryGetProperty(name, out var v) && v.ValueKind == JsonValueKind.True;
            var amountOk = obj.TryGetProperty("amount_cents", out var cents) && cents.TryGetInt64(out var c) && c == donation.AmountEgp * 100L;
            var currencyOk = obj.TryGetProperty("currency", out var cur) && cur.GetString() == "EGP";
            var now = clock.GetUtcNow();
            if (!amountOk || !currencyOk)
            {
                donation.PaymentStatus = DonationStatus.Failed;
                donation.FailureReason = "amount_mismatch";
                donation.UpdatedAt = now;
                await db.SaveChangesAsync(ct);
                throw ApiException.BadRequest("amount_mismatch");
            }
            var success = Flag("success") && !Flag("pending") && !Flag("error_occured");
            donation.PaymentStatus = success ? DonationStatus.Confirmed : DonationStatus.Failed;
            donation.ConfirmedAt = success ? now : null;
            if (obj.TryGetProperty("id", out var txId)) donation.ProviderReference = txId.ToString();
            donation.UpdatedAt = now;
            await db.SaveChangesAsync(ct);
            return success ? "confirmed" : "failed";
        }

        public async Task<IReadOnlyList<object>> AllAsync(CancellationToken ct) =>
            (await db.Donations.AsNoTracking().OrderByDescending(d => d.CreatedAt).Take(200).ToListAsync(ct))
                .Select(d => (object)new { d.Id, d.AmountEgp, d.Currency, d.Purpose, d.PaymentStatus, d.IsSandbox, d.Provider, d.ConfirmedAt, d.CreatedAt })
                .ToList();
    }
}
