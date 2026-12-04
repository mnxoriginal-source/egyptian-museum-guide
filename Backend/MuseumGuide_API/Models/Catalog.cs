namespace MuseumGuide_API.Models
{
    public enum VerificationStatus { Verified, Unverified, Illustrative }

    /// <summary>A collection: pharaohs, gods, treasures, tombs.</summary>
    public class Category
    {
        public string Id { get; set; } = "";
        public string NameEn { get; set; } = "";
        public string NameAr { get; set; } = "";
        public string DescriptionEn { get; set; } = "";
        public string DescriptionAr { get; set; } = "";
        public int SortOrder { get; set; }
        public List<Artifact> Artifacts { get; set; } = [];
    }

    public class Artifact
    {
        public string Id { get; set; } = "";
        public string NameEn { get; set; } = "";
        public string NameAr { get; set; } = "";
        public string CategoryId { get; set; } = "";
        public Category? Category { get; set; }
        public string PeriodEn { get; set; } = "";
        public string PeriodAr { get; set; } = "";
        public string SummaryEn { get; set; } = "";
        public string SummaryAr { get; set; } = "";
        public string DescriptionEn { get; set; } = "";
        public string DescriptionAr { get; set; } = "";
        public string DiscoveryEn { get; set; } = "Not verified";
        public string DiscoveryAr { get; set; } = "غير موثق";
        public string LocationEn { get; set; } = "Not verified";
        public string LocationAr { get; set; } = "غير موثق";
        /// <summary>Uploaded photo (relative "/uploads/..." path) or an external https URL.</summary>
        public string? ImageUrl { get; set; }
        /// <summary>GLB/glTF model. Null means no real 3D scan exists.</summary>
        public string? ModelUrl { get; set; }
        public string? SourceUrl { get; set; }
        public VerificationStatus VerificationStatus { get; set; } = VerificationStatus.Unverified;
        public bool IsDemo { get; set; } = true;
        /// <summary>Printed label code, scanned as "EMSG:&lt;code&gt;".</summary>
        public string? QrCode { get; set; }
        public bool Featured { get; set; }
        public int SortOrder { get; set; }
        public string? HallId { get; set; }
        public Hall? Hall { get; set; }
        /// <summary>Whether staff verified the hall assignment.</summary>
        public bool LocationVerified { get; set; }
        public List<AudioGuide> AudioGuides { get; set; } = [];
        public DateTimeOffset CreatedAt { get; set; }
        public DateTimeOffset UpdatedAt { get; set; }
    }

    public class AudioGuide
    {
        public Guid Id { get; set; }
        public string ArtifactId { get; set; } = "";
        public Artifact? Artifact { get; set; }
        /// <summary>"ar" or "en".</summary>
        public string Language { get; set; } = "ar";
        public string? AudioUrl { get; set; }
        public string Transcript { get; set; } = "";
        public bool Verified { get; set; }
        public int? DurationSeconds { get; set; }
    }

    public class Floor
    {
        public string Id { get; set; } = "";
        public string NameEn { get; set; } = "";
        public string NameAr { get; set; } = "";
        public int SortOrder { get; set; }
        public bool Verified { get; set; }
        public double? PlanWidthM { get; set; }
        public double? PlanHeightM { get; set; }
        public List<Hall> Halls { get; set; } = [];
    }

    public class Hall
    {
        public string Id { get; set; } = "";
        public string? FloorId { get; set; }
        public Floor? Floor { get; set; }
        public string NameEn { get; set; } = "";
        public string NameAr { get; set; } = "";
        public string DescriptionEn { get; set; } = "";
        public string DescriptionAr { get; set; } = "";
        public bool Verified { get; set; }
        /// <summary>Rectangle on the floor plan in metres; null until imported from an official plan.</summary>
        public double? XM { get; set; }
        public double? YM { get; set; }
        public double? WidthM { get; set; }
        public double? HeightM { get; set; }
        public bool? WheelchairAccessible { get; set; }
        public string? QrCode { get; set; }
    }

    public class HallConnection
    {
        public Guid Id { get; set; }
        public string FromHallId { get; set; } = "";
        public Hall? FromHall { get; set; }
        public string ToHallId { get; set; } = "";
        public Hall? ToHall { get; set; }
        public double? DistanceM { get; set; }
        /// <summary>walkway, stairs, elevator, ramp, escalator.</summary>
        public string ConnectionType { get; set; } = "walkway";
        public bool WheelchairAccessible { get; set; }
        public bool Bidirectional { get; set; } = true;
        public bool Verified { get; set; }
    }

    public class Notification
    {
        public Guid Id { get; set; }
        public string TitleEn { get; set; } = "";
        public string TitleAr { get; set; } = "";
        public string BodyEn { get; set; } = "";
        public string BodyAr { get; set; } = "";
        /// <summary>announcement, exhibition, closure, event.</summary>
        public string Kind { get; set; } = "announcement";
        public string? ArtifactId { get; set; }
        public DateTimeOffset? PublishedAt { get; set; }
        public DateTimeOffset? ExpiresAt { get; set; }
        public string? CreatedById { get; set; }
        public DateTimeOffset CreatedAt { get; set; }
    }
}
