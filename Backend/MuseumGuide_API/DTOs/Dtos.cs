using System.ComponentModel.DataAnnotations;
using MuseumGuide_API.Models;

// All JSON is snake_case (configured in Program.cs): NameEn -> "name_en".
namespace MuseumGuide_API.DTOs
{
    // ---- Catalog (public) -----------------------------------------------------------------
    public record CategoryDto(string Id, string NameEn, string NameAr, string DescriptionEn, string DescriptionAr, int SortOrder);

    public record AudioGuideDto(string Language, string? AudioUrl, string Transcript, bool Verified, int? DurationSeconds);

    public record ArtifactDto(
        string Id, string NameEn, string NameAr, string CategoryId,
        string PeriodEn, string PeriodAr, string SummaryEn, string SummaryAr,
        string DescriptionEn, string DescriptionAr, string DiscoveryEn, string DiscoveryAr,
        string LocationEn, string LocationAr, string? ImageUrl, string? ModelUrl, string? SourceUrl,
        VerificationStatus VerificationStatus, bool IsDemo, string? QrCode, bool Featured, int SortOrder,
        string? HallId, bool LocationVerified, IReadOnlyList<AudioGuideDto> AudioGuides);

    public record CatalogDto(IReadOnlyList<CategoryDto> Categories, IReadOnlyList<ArtifactDto> Artifacts, DateTimeOffset GeneratedAt);

    public record FloorDto(string Id, string NameEn, string NameAr, int SortOrder, bool Verified, double? PlanWidthM, double? PlanHeightM);

    public record HallDto(string Id, string? FloorId, string NameEn, string NameAr, string DescriptionEn, string DescriptionAr,
        bool Verified, [property: System.Text.Json.Serialization.JsonPropertyName("x_m")] double? XM, [property: System.Text.Json.Serialization.JsonPropertyName("y_m")] double? YM, double? WidthM, double? HeightM, bool? WheelchairAccessible, string? QrCode);

    public record HallConnectionDto(string FromHallId, string ToHallId, double? DistanceM, string ConnectionType,
        bool WheelchairAccessible, bool Bidirectional, bool Verified);

    public record MapDto(IReadOnlyList<FloorDto> Floors, IReadOnlyList<HallDto> Halls, IReadOnlyList<HallConnectionDto> Connections);

    public record NotificationDto(Guid Id, string TitleEn, string TitleAr, string BodyEn, string BodyAr, string Kind,
        string? ArtifactId, DateTimeOffset? PublishedAt, DateTimeOffset? ExpiresAt);

    // ---- Visitor access -------------------------------------------------------------------
    public record RedeemRequest([Required, MaxLength(40)] string Code);

    // ---- Visitor data ---------------------------------------------------------------------
    public record IdListDto(IReadOnlyList<string> ArtifactIds);

    public record JourneyDto(
        [Required] Guid Id,
        [MaxLength(80)] string Title,
        [Range(10, 480)] int DurationMinutes,
        [Required, MaxLength(40)] List<string> ArtifactIds,
        [MaxLength(10)] List<string>? Interests,
        [MaxLength(40)] List<string>? CompletedArtifactIds,
        DateTimeOffset? StartedAt,
        DateTimeOffset? CompletedAt);

    public record QrResolveRequest([Required, MaxLength(512)] string Payload);

    public record CompanionTurn([Required] string Role, [Required, MaxLength(4000)] string Content);

    public record CompanionRequest(
        [Required, MaxLength(1000)] string Message,
        [MaxLength(2)] string? Locale,
        [MaxLength(80)] string? ArtifactId,
        [MaxLength(40)] List<CompanionTurn>? History);

    public record CompanionResponse(string Answer, IReadOnlyList<string> ArtifactIds, int GroundedOn);

    // ---- Donations -----------------------------------------------------------------------
    public record DonationRequest([Range(1, 1_000_000)] int AmountEgp, [Required] string Purpose);

    public record DonationDto(Guid Id, int AmountEgp, string Currency, string Purpose, DonationStatus PaymentStatus,
        bool IsSandbox, DateTimeOffset? ConfirmedAt, DateTimeOffset CreatedAt);

    public record DonationStartDto(string Mode, DonationDto Donation, string? CheckoutUrl);

    // ---- Staff auth -----------------------------------------------------------------------
    public record LoginRequest([Required, EmailAddress, MaxLength(256)] string Email, [Required, MaxLength(128)] string Password);

    public record StaffUserDto(string Id, string Email, string FullName, IReadOnlyList<string> Roles);

    public record LoginResponse(string AccessToken, DateTimeOffset ExpiresAt, StaffUserDto User);

    // ---- Admin ------------------------------------------------------------------------------
    public record GenerateCodesRequest(
        [Range(1, 200)] int Count = 1,
        [Range(1, 720)] int ValidHours = 24,
        [Range(15, 1440)] int SessionMinutes = 480,
        [MaxLength(80)] string? Label = null);

    public record ArtifactUpsertRequest(
        [Required, MaxLength(200)] string NameEn,
        [Required, MaxLength(200)] string NameAr,
        [Required, MaxLength(80)] string CategoryId,
        [Required, MaxLength(200)] string PeriodEn,
        [Required, MaxLength(200)] string PeriodAr,
        [Required, MaxLength(1000)] string SummaryEn,
        [Required, MaxLength(1000)] string SummaryAr,
        [Required] string DescriptionEn,
        [Required] string DescriptionAr,
        [MaxLength(1000)] string? DiscoveryEn,
        [MaxLength(1000)] string? DiscoveryAr,
        [MaxLength(1000)] string? LocationEn,
        [MaxLength(1000)] string? LocationAr,
        [MaxLength(1000)] string? SourceUrl,
        [MaxLength(40)] string? QrCode,
        int SortOrder,
        VerificationStatus VerificationStatus,
        bool Featured);

    public record LocationRequest([MaxLength(80)] string? HallId, bool Verified);

    public record TranscriptRequest([MaxLength(20000)] string Transcript);

    public record CategoryUpsertRequest([Required, MaxLength(120)] string NameEn, [Required, MaxLength(120)] string NameAr,
        [MaxLength(2000)] string? DescriptionEn, [MaxLength(2000)] string? DescriptionAr, int? SortOrder);

    public record FloorUpsertRequest([Required, MaxLength(120)] string NameEn, [Required, MaxLength(120)] string NameAr,
        int SortOrder, bool Verified, double? PlanWidthM, double? PlanHeightM);

    public record HallUpsertRequest([MaxLength(80)] string? FloorId, [Required, MaxLength(120)] string NameEn, [Required, MaxLength(120)] string NameAr,
        [MaxLength(2000)] string? DescriptionEn, [MaxLength(2000)] string? DescriptionAr, bool Verified,
        [property: System.Text.Json.Serialization.JsonPropertyName("x_m")] double? XM, [property: System.Text.Json.Serialization.JsonPropertyName("y_m")] double? YM, double? WidthM, double? HeightM, bool? WheelchairAccessible, [MaxLength(40)] string? QrCode);

    public record ConnectionUpsertRequest([Required, MaxLength(80)] string FromHallId, [Required, MaxLength(80)] string ToHallId,
        double? DistanceM, [Required] string ConnectionType, bool WheelchairAccessible, bool Bidirectional, bool Verified);

    public record NotificationUpsertRequest([Required, MaxLength(200)] string TitleEn, [Required, MaxLength(200)] string TitleAr,
        [MaxLength(2000)] string? BodyEn, [MaxLength(2000)] string? BodyAr, [Required] string Kind,
        [MaxLength(80)] string? ArtifactId, DateTimeOffset? PublishedAt, DateTimeOffset? ExpiresAt);

    public record CreateStaffRequest([Required, EmailAddress, MaxLength(256)] string Email, [Required, MinLength(8), MaxLength(128)] string Password,
        [MaxLength(120)] string? FullName, [Required] string Role);

    public record UploadResult(string Url);
}
