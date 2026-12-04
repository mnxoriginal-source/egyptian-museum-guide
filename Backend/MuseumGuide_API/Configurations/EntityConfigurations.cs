using MuseumGuide_API.Models;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace MuseumGuide_API.Configurations
{
    internal static class Ids
    {
        public const int Slug = 80;
    }

    public class CategoryConfig : IEntityTypeConfiguration<Category>
    {
        public void Configure(EntityTypeBuilder<Category> b)
        {
            b.HasKey(x => x.Id);
            b.Property(x => x.Id).HasMaxLength(Ids.Slug);
            b.Property(x => x.NameEn).HasMaxLength(120).IsRequired();
            b.Property(x => x.NameAr).HasMaxLength(120).IsRequired();
            b.Property(x => x.DescriptionEn).HasMaxLength(2000);
            b.Property(x => x.DescriptionAr).HasMaxLength(2000);
        }
    }

    public class ArtifactConfig : IEntityTypeConfiguration<Artifact>
    {
        public void Configure(EntityTypeBuilder<Artifact> b)
        {
            b.HasKey(x => x.Id);
            b.Property(x => x.Id).HasMaxLength(Ids.Slug);
            b.Property(x => x.NameEn).HasMaxLength(200).IsRequired();
            b.Property(x => x.NameAr).HasMaxLength(200).IsRequired();
            b.Property(x => x.CategoryId).HasMaxLength(Ids.Slug);
            foreach (var p in new[] { nameof(Artifact.PeriodEn), nameof(Artifact.PeriodAr) }) b.Property(p).HasMaxLength(200);
            foreach (var p in new[] { nameof(Artifact.SummaryEn), nameof(Artifact.SummaryAr), nameof(Artifact.DiscoveryEn), nameof(Artifact.DiscoveryAr), nameof(Artifact.LocationEn), nameof(Artifact.LocationAr) }) b.Property(p).HasMaxLength(1000);
            b.Property(x => x.ImageUrl).HasMaxLength(1000);
            b.Property(x => x.ModelUrl).HasMaxLength(1000);
            b.Property(x => x.SourceUrl).HasMaxLength(1000);
            b.Property(x => x.QrCode).HasMaxLength(40);
            b.Property(x => x.HallId).HasMaxLength(Ids.Slug);
            b.Property(x => x.VerificationStatus).HasConversion<string>().HasMaxLength(20);
            b.HasIndex(x => x.QrCode).IsUnique().HasFilter("[QrCode] IS NOT NULL");
            b.HasIndex(x => x.CategoryId);
            b.HasIndex(x => x.Featured);
            b.HasOne(x => x.Category).WithMany(c => c.Artifacts).HasForeignKey(x => x.CategoryId).OnDelete(DeleteBehavior.Restrict);
            b.HasOne(x => x.Hall).WithMany().HasForeignKey(x => x.HallId).OnDelete(DeleteBehavior.SetNull);
        }
    }

    public class AudioGuideConfig : IEntityTypeConfiguration<AudioGuide>
    {
        public void Configure(EntityTypeBuilder<AudioGuide> b)
        {
            b.HasKey(x => x.Id);
            b.Property(x => x.ArtifactId).HasMaxLength(Ids.Slug);
            b.Property(x => x.Language).HasMaxLength(2);
            b.Property(x => x.AudioUrl).HasMaxLength(1000);
            b.HasIndex(x => new { x.ArtifactId, x.Language }).IsUnique();
            b.ToTable(t => t.HasCheckConstraint("CK_AudioGuides_Language", "[Language] IN ('ar', 'en')"));
            b.HasOne(x => x.Artifact).WithMany(a => a.AudioGuides).HasForeignKey(x => x.ArtifactId).OnDelete(DeleteBehavior.Cascade);
        }
    }

    public class FloorConfig : IEntityTypeConfiguration<Floor>
    {
        public void Configure(EntityTypeBuilder<Floor> b)
        {
            b.HasKey(x => x.Id);
            b.Property(x => x.Id).HasMaxLength(Ids.Slug);
            b.Property(x => x.NameEn).HasMaxLength(120);
            b.Property(x => x.NameAr).HasMaxLength(120);
        }
    }

    public class HallConfig : IEntityTypeConfiguration<Hall>
    {
        public void Configure(EntityTypeBuilder<Hall> b)
        {
            b.HasKey(x => x.Id);
            b.Property(x => x.Id).HasMaxLength(Ids.Slug);
            b.Property(x => x.FloorId).HasMaxLength(Ids.Slug);
            b.Property(x => x.NameEn).HasMaxLength(120);
            b.Property(x => x.NameAr).HasMaxLength(120);
            b.Property(x => x.DescriptionEn).HasMaxLength(2000);
            b.Property(x => x.DescriptionAr).HasMaxLength(2000);
            b.Property(x => x.QrCode).HasMaxLength(40);
            b.HasIndex(x => x.QrCode).IsUnique().HasFilter("[QrCode] IS NOT NULL");
            b.HasOne(x => x.Floor).WithMany(f => f.Halls).HasForeignKey(x => x.FloorId).OnDelete(DeleteBehavior.SetNull);
        }
    }

    public class HallConnectionConfig : IEntityTypeConfiguration<HallConnection>
    {
        public void Configure(EntityTypeBuilder<HallConnection> b)
        {
            b.HasKey(x => x.Id);
            b.Property(x => x.FromHallId).HasMaxLength(Ids.Slug);
            b.Property(x => x.ToHallId).HasMaxLength(Ids.Slug);
            b.Property(x => x.ConnectionType).HasMaxLength(20);
            b.HasIndex(x => new { x.FromHallId, x.ToHallId }).IsUnique();
            b.ToTable(t =>
            {
                t.HasCheckConstraint("CK_HallConnections_Distinct", "[FromHallId] <> [ToHallId]");
                t.HasCheckConstraint("CK_HallConnections_Distance", "[DistanceM] IS NULL OR [DistanceM] > 0");
                t.HasCheckConstraint("CK_HallConnections_Type", "[ConnectionType] IN ('walkway', 'stairs', 'elevator', 'ramp', 'escalator')");
            });
            // SQL Server forbids two cascade paths to the same table, so connections are removed by the service.
            b.HasOne(x => x.FromHall).WithMany().HasForeignKey(x => x.FromHallId).OnDelete(DeleteBehavior.Restrict);
            b.HasOne(x => x.ToHall).WithMany().HasForeignKey(x => x.ToHallId).OnDelete(DeleteBehavior.Restrict);
        }
    }

    public class NotificationConfig : IEntityTypeConfiguration<Notification>
    {
        public void Configure(EntityTypeBuilder<Notification> b)
        {
            b.HasKey(x => x.Id);
            b.Property(x => x.TitleEn).HasMaxLength(200).IsRequired();
            b.Property(x => x.TitleAr).HasMaxLength(200).IsRequired();
            b.Property(x => x.BodyEn).HasMaxLength(2000);
            b.Property(x => x.BodyAr).HasMaxLength(2000);
            b.Property(x => x.Kind).HasMaxLength(20);
            b.Property(x => x.ArtifactId).HasMaxLength(Ids.Slug);
            b.HasIndex(x => x.PublishedAt);
            b.ToTable(t => t.HasCheckConstraint("CK_Notifications_Kind", "[Kind] IN ('announcement', 'exhibition', 'closure', 'event')"));
        }
    }

    public class AccessCodeConfig : IEntityTypeConfiguration<AccessCode>
    {
        public void Configure(EntityTypeBuilder<AccessCode> b)
        {
            b.HasKey(x => x.Id);
            b.Property(x => x.CodeHash).HasMaxLength(64).IsRequired();
            b.Property(x => x.CodeHint).HasMaxLength(4);
            b.Property(x => x.Label).HasMaxLength(80);
            b.HasIndex(x => x.CodeHash).IsUnique();
            b.HasIndex(x => x.CreatedAt);
            b.ToTable(t => t.HasCheckConstraint("CK_AccessCodes_SessionMinutes", "[SessionMinutes] BETWEEN 15 AND 1440"));
        }
    }

    public class VisitSessionConfig : IEntityTypeConfiguration<VisitSession>
    {
        public void Configure(EntityTypeBuilder<VisitSession> b)
        {
            b.HasKey(x => x.Id);
            b.Property(x => x.TokenHash).HasMaxLength(64).IsRequired();
            b.HasIndex(x => x.TokenHash).IsUnique();
            b.HasOne(x => x.AccessCode).WithMany(c => c.Sessions).HasForeignKey(x => x.AccessCodeId).OnDelete(DeleteBehavior.Restrict);
        }
    }

    public class AccessEventConfig : IEntityTypeConfiguration<AccessEvent>
    {
        public void Configure(EntityTypeBuilder<AccessEvent> b)
        {
            b.HasKey(x => x.Id);
            b.Property(x => x.Event).HasMaxLength(40);
            b.Property(x => x.ClientFingerprint).HasMaxLength(32);
            b.HasIndex(x => x.CreatedAt);
            b.HasIndex(x => new { x.ClientFingerprint, x.CreatedAt });
        }
    }

    public class FavoriteConfig : IEntityTypeConfiguration<Favorite>
    {
        public void Configure(EntityTypeBuilder<Favorite> b)
        {
            b.HasKey(x => new { x.VisitSessionId, x.ArtifactId });
            b.Property(x => x.ArtifactId).HasMaxLength(Ids.Slug);
            b.HasOne<VisitSession>().WithMany().HasForeignKey(x => x.VisitSessionId).OnDelete(DeleteBehavior.Cascade);
            b.HasOne<Artifact>().WithMany().HasForeignKey(x => x.ArtifactId).OnDelete(DeleteBehavior.Cascade);
        }
    }

    public class VisitedArtifactConfig : IEntityTypeConfiguration<VisitedArtifact>
    {
        public void Configure(EntityTypeBuilder<VisitedArtifact> b)
        {
            b.HasKey(x => new { x.VisitSessionId, x.ArtifactId });
            b.Property(x => x.ArtifactId).HasMaxLength(Ids.Slug);
            b.HasOne<VisitSession>().WithMany().HasForeignKey(x => x.VisitSessionId).OnDelete(DeleteBehavior.Cascade);
            b.HasOne<Artifact>().WithMany().HasForeignKey(x => x.ArtifactId).OnDelete(DeleteBehavior.Cascade);
        }
    }

    public class JourneyConfig : IEntityTypeConfiguration<Journey>
    {
        public void Configure(EntityTypeBuilder<Journey> b)
        {
            b.HasKey(x => x.Id);
            b.Property(x => x.Title).HasMaxLength(80);
            b.HasIndex(x => x.VisitSessionId);
            b.ToTable(t => t.HasCheckConstraint("CK_Journeys_Duration", "[DurationMinutes] BETWEEN 10 AND 480"));
            b.HasOne<VisitSession>().WithMany().HasForeignKey(x => x.VisitSessionId).OnDelete(DeleteBehavior.Cascade);
        }
    }

    public class DonationConfig : IEntityTypeConfiguration<Donation>
    {
        public void Configure(EntityTypeBuilder<Donation> b)
        {
            b.HasKey(x => x.Id);
            b.Property(x => x.Currency).HasMaxLength(3);
            b.Property(x => x.Purpose).HasMaxLength(40);
            b.Property(x => x.Provider).HasMaxLength(20);
            b.Property(x => x.ProviderReference).HasMaxLength(100);
            b.Property(x => x.CheckoutUrl).HasMaxLength(2000);
            b.Property(x => x.FailureReason).HasMaxLength(200);
            b.Property(x => x.PaymentStatus).HasConversion<string>().HasMaxLength(20);
            b.HasIndex(x => new { x.VisitSessionId, x.CreatedAt });
            b.HasIndex(x => new { x.Provider, x.ProviderReference }).IsUnique().HasFilter("[ProviderReference] IS NOT NULL");
            b.ToTable(t =>
            {
                t.HasCheckConstraint("CK_Donations_Amount", "[AmountEgp] BETWEEN 1 AND 1000000");
                t.HasCheckConstraint("CK_Donations_Purpose", "[Purpose] IN ('heritage_preservation', 'education', 'conservation')");
            });
            b.HasOne<VisitSession>().WithMany().HasForeignKey(x => x.VisitSessionId).OnDelete(DeleteBehavior.SetNull);
        }
    }
}
