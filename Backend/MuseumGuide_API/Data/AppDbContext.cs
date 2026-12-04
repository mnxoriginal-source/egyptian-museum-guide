using MuseumGuide_API.Models;
using Microsoft.AspNetCore.Identity.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore;

namespace MuseumGuide_API.Data
{
    public class AppDbContext(DbContextOptions<AppDbContext> options) : IdentityDbContext<ApplicationUser>(options)
    {
        public DbSet<Category> Categories => Set<Category>();
        public DbSet<Artifact> Artifacts => Set<Artifact>();
        public DbSet<AudioGuide> AudioGuides => Set<AudioGuide>();
        public DbSet<Floor> Floors => Set<Floor>();
        public DbSet<Hall> Halls => Set<Hall>();
        public DbSet<HallConnection> HallConnections => Set<HallConnection>();
        public DbSet<Notification> Notifications => Set<Notification>();
        public DbSet<AccessCode> AccessCodes => Set<AccessCode>();
        public DbSet<VisitSession> VisitSessions => Set<VisitSession>();
        public DbSet<AccessEvent> AccessEvents => Set<AccessEvent>();
        public DbSet<Favorite> Favorites => Set<Favorite>();
        public DbSet<VisitedArtifact> VisitedArtifacts => Set<VisitedArtifact>();
        public DbSet<Journey> Journeys => Set<Journey>();
        public DbSet<Donation> Donations => Set<Donation>();

        protected override void OnModelCreating(ModelBuilder builder)
        {
            base.OnModelCreating(builder);
            builder.ApplyConfigurationsFromAssembly(typeof(AppDbContext).Assembly);
        }
    }
}
