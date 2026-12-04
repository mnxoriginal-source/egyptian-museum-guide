using Microsoft.AspNetCore.Identity;

namespace MuseumGuide_API.Models
{
    /// <summary>Museum staff account (admins and staff). Visitors never get an account.</summary>
    public class ApplicationUser : IdentityUser
    {
        public string FullName { get; set; } = "";
        public bool IsActive { get; set; } = true;
        public DateTimeOffset CreatedAt { get; set; }
    }

    public static class Roles
    {
        public const string Admin = "Admin";
        public const string Staff = "Staff";
        public const string Visitor = "Visitor";
        public static readonly string[] All = [Admin, Staff];
    }

    /// <summary>A visit code handed out at the entrance. Only the SHA-256 hash is stored.</summary>
    public class AccessCode
    {
        public Guid Id { get; set; }
        public string CodeHash { get; set; } = "";
        /// <summary>Last two characters, so staff can tell codes apart.</summary>
        public string CodeHint { get; set; } = "";
        public string Label { get; set; } = "";
        public DateTimeOffset ExpiresAt { get; set; }
        public DateTimeOffset? UsedAt { get; set; }
        public DateTimeOffset? RevokedAt { get; set; }
        public int SessionMinutes { get; set; } = 480;
        public string? CreatedById { get; set; }
        public DateTimeOffset CreatedAt { get; set; }
        public List<VisitSession> Sessions { get; set; } = [];
    }

    /// <summary>Expiring visit opened by redeeming a code. Only the token hash is stored.</summary>
    public class VisitSession
    {
        public Guid Id { get; set; }
        public Guid AccessCodeId { get; set; }
        public AccessCode? AccessCode { get; set; }
        public string TokenHash { get; set; } = "";
        public DateTimeOffset StartedAt { get; set; }
        public DateTimeOffset ExpiresAt { get; set; }
        public DateTimeOffset? RevokedAt { get; set; }
        public string? RevokedById { get; set; }
        public DateTimeOffset? LastSeenAt { get; set; }
    }

    /// <summary>Audit trail of entry attempts and staff actions on codes.</summary>
    public class AccessEvent
    {
        public long Id { get; set; }
        public string Event { get; set; } = "";
        public Guid? CodeId { get; set; }
        public Guid? SessionId { get; set; }
        public string? ActorId { get; set; }
        /// <summary>Salted hash of the client IP, never the IP itself.</summary>
        public string? ClientFingerprint { get; set; }
        public DateTimeOffset CreatedAt { get; set; }
    }

    public class Favorite
    {
        public Guid VisitSessionId { get; set; }
        public string ArtifactId { get; set; } = "";
        public DateTimeOffset CreatedAt { get; set; }
    }

    public class VisitedArtifact
    {
        public Guid VisitSessionId { get; set; }
        public string ArtifactId { get; set; } = "";
        public DateTimeOffset VisitedAt { get; set; }
    }

    public class Journey
    {
        public Guid Id { get; set; }
        public Guid VisitSessionId { get; set; }
        public string Title { get; set; } = "";
        public int DurationMinutes { get; set; }
        /// <summary>JSON arrays, kept as text so the order of stops is preserved exactly.</summary>
        public string ArtifactIdsJson { get; set; } = "[]";
        public string InterestsJson { get; set; } = "[]";
        public string CompletedIdsJson { get; set; } = "[]";
        public DateTimeOffset? StartedAt { get; set; }
        public DateTimeOffset? CompletedAt { get; set; }
        public DateTimeOffset UpdatedAt { get; set; }
    }

    public enum DonationStatus { Pending, Confirmed, Failed, Refunded }

    public class Donation
    {
        public Guid Id { get; set; }
        public Guid? VisitSessionId { get; set; }
        public int AmountEgp { get; set; }
        public string Currency { get; set; } = "EGP";
        /// <summary>heritage_preservation, education, conservation.</summary>
        public string Purpose { get; set; } = "heritage_preservation";
        public DonationStatus PaymentStatus { get; set; } = DonationStatus.Pending;
        public bool IsSandbox { get; set; }
        /// <summary>sandbox or paymob.</summary>
        public string Provider { get; set; } = "sandbox";
        public string? ProviderReference { get; set; }
        public string? CheckoutUrl { get; set; }
        public string? FailureReason { get; set; }
        public DateTimeOffset? ConfirmedAt { get; set; }
        public DateTimeOffset CreatedAt { get; set; }
        public DateTimeOffset UpdatedAt { get; set; }
    }
}
