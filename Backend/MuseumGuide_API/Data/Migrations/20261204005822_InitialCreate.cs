using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace MuseumGuide_API.Data.Migrations;

/// <inheritdoc />
public partial class _20261204005822_InitialCreate : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.CreateTable(
            name: "AccessCodes",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                CodeHash = table.Column<string>(type: "nvarchar(64)", maxLength: 64, nullable: false),
                CodeHint = table.Column<string>(type: "nvarchar(4)", maxLength: 4, nullable: false),
                Label = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: false),
                ExpiresAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false),
                UsedAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                RevokedAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                SessionMinutes = table.Column<int>(type: "int", nullable: false),
                CreatedById = table.Column<string>(type: "nvarchar(max)", nullable: true),
                CreatedAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_AccessCodes", x => x.Id);
                table.CheckConstraint("CK_AccessCodes_SessionMinutes", "[SessionMinutes] BETWEEN 15 AND 1440");
            });

        migrationBuilder.CreateTable(
            name: "AccessEvents",
            columns: table => new
            {
                Id = table.Column<long>(type: "bigint", nullable: false)
                    .Annotation("SqlServer:Identity", "1, 1"),
                Event = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: false),
                CodeId = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                SessionId = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                ActorId = table.Column<string>(type: "nvarchar(max)", nullable: true),
                ClientFingerprint = table.Column<string>(type: "nvarchar(32)", maxLength: 32, nullable: true),
                CreatedAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_AccessEvents", x => x.Id);
            });

        migrationBuilder.CreateTable(
            name: "AspNetRoles",
            columns: table => new
            {
                Id = table.Column<string>(type: "nvarchar(450)", nullable: false),
                Name = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                NormalizedName = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                ConcurrencyStamp = table.Column<string>(type: "nvarchar(max)", nullable: true)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_AspNetRoles", x => x.Id);
            });

        migrationBuilder.CreateTable(
            name: "AspNetUsers",
            columns: table => new
            {
                Id = table.Column<string>(type: "nvarchar(450)", nullable: false),
                FullName = table.Column<string>(type: "nvarchar(max)", nullable: false),
                IsActive = table.Column<bool>(type: "bit", nullable: false),
                CreatedAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false),
                UserName = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                NormalizedUserName = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                Email = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                NormalizedEmail = table.Column<string>(type: "nvarchar(256)", maxLength: 256, nullable: true),
                EmailConfirmed = table.Column<bool>(type: "bit", nullable: false),
                PasswordHash = table.Column<string>(type: "nvarchar(max)", nullable: true),
                SecurityStamp = table.Column<string>(type: "nvarchar(max)", nullable: true),
                ConcurrencyStamp = table.Column<string>(type: "nvarchar(max)", nullable: true),
                PhoneNumber = table.Column<string>(type: "nvarchar(max)", nullable: true),
                PhoneNumberConfirmed = table.Column<bool>(type: "bit", nullable: false),
                TwoFactorEnabled = table.Column<bool>(type: "bit", nullable: false),
                LockoutEnd = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                LockoutEnabled = table.Column<bool>(type: "bit", nullable: false),
                AccessFailedCount = table.Column<int>(type: "int", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_AspNetUsers", x => x.Id);
            });

        migrationBuilder.CreateTable(
            name: "Categories",
            columns: table => new
            {
                Id = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: false),
                NameEn = table.Column<string>(type: "nvarchar(120)", maxLength: 120, nullable: false),
                NameAr = table.Column<string>(type: "nvarchar(120)", maxLength: 120, nullable: false),
                DescriptionEn = table.Column<string>(type: "nvarchar(2000)", maxLength: 2000, nullable: false),
                DescriptionAr = table.Column<string>(type: "nvarchar(2000)", maxLength: 2000, nullable: false),
                SortOrder = table.Column<int>(type: "int", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_Categories", x => x.Id);
            });

        migrationBuilder.CreateTable(
            name: "Floors",
            columns: table => new
            {
                Id = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: false),
                NameEn = table.Column<string>(type: "nvarchar(120)", maxLength: 120, nullable: false),
                NameAr = table.Column<string>(type: "nvarchar(120)", maxLength: 120, nullable: false),
                SortOrder = table.Column<int>(type: "int", nullable: false),
                Verified = table.Column<bool>(type: "bit", nullable: false),
                PlanWidthM = table.Column<double>(type: "float", nullable: true),
                PlanHeightM = table.Column<double>(type: "float", nullable: true)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_Floors", x => x.Id);
            });

        migrationBuilder.CreateTable(
            name: "Notifications",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                TitleEn = table.Column<string>(type: "nvarchar(200)", maxLength: 200, nullable: false),
                TitleAr = table.Column<string>(type: "nvarchar(200)", maxLength: 200, nullable: false),
                BodyEn = table.Column<string>(type: "nvarchar(2000)", maxLength: 2000, nullable: false),
                BodyAr = table.Column<string>(type: "nvarchar(2000)", maxLength: 2000, nullable: false),
                Kind = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: false),
                ArtifactId = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: true),
                PublishedAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                ExpiresAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                CreatedById = table.Column<string>(type: "nvarchar(max)", nullable: true),
                CreatedAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_Notifications", x => x.Id);
                table.CheckConstraint("CK_Notifications_Kind", "[Kind] IN ('announcement', 'exhibition', 'closure', 'event')");
            });

        migrationBuilder.CreateTable(
            name: "VisitSessions",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                AccessCodeId = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                TokenHash = table.Column<string>(type: "nvarchar(64)", maxLength: 64, nullable: false),
                StartedAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false),
                ExpiresAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false),
                RevokedAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                RevokedById = table.Column<string>(type: "nvarchar(max)", nullable: true),
                LastSeenAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_VisitSessions", x => x.Id);
                table.ForeignKey(
                    name: "FK_VisitSessions_AccessCodes_AccessCodeId",
                    column: x => x.AccessCodeId,
                    principalTable: "AccessCodes",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Restrict);
            });

        migrationBuilder.CreateTable(
            name: "AspNetRoleClaims",
            columns: table => new
            {
                Id = table.Column<int>(type: "int", nullable: false)
                    .Annotation("SqlServer:Identity", "1, 1"),
                RoleId = table.Column<string>(type: "nvarchar(450)", nullable: false),
                ClaimType = table.Column<string>(type: "nvarchar(max)", nullable: true),
                ClaimValue = table.Column<string>(type: "nvarchar(max)", nullable: true)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_AspNetRoleClaims", x => x.Id);
                table.ForeignKey(
                    name: "FK_AspNetRoleClaims_AspNetRoles_RoleId",
                    column: x => x.RoleId,
                    principalTable: "AspNetRoles",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateTable(
            name: "AspNetUserClaims",
            columns: table => new
            {
                Id = table.Column<int>(type: "int", nullable: false)
                    .Annotation("SqlServer:Identity", "1, 1"),
                UserId = table.Column<string>(type: "nvarchar(450)", nullable: false),
                ClaimType = table.Column<string>(type: "nvarchar(max)", nullable: true),
                ClaimValue = table.Column<string>(type: "nvarchar(max)", nullable: true)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_AspNetUserClaims", x => x.Id);
                table.ForeignKey(
                    name: "FK_AspNetUserClaims_AspNetUsers_UserId",
                    column: x => x.UserId,
                    principalTable: "AspNetUsers",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateTable(
            name: "AspNetUserLogins",
            columns: table => new
            {
                LoginProvider = table.Column<string>(type: "nvarchar(450)", nullable: false),
                ProviderKey = table.Column<string>(type: "nvarchar(450)", nullable: false),
                ProviderDisplayName = table.Column<string>(type: "nvarchar(max)", nullable: true),
                UserId = table.Column<string>(type: "nvarchar(450)", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_AspNetUserLogins", x => new { x.LoginProvider, x.ProviderKey });
                table.ForeignKey(
                    name: "FK_AspNetUserLogins_AspNetUsers_UserId",
                    column: x => x.UserId,
                    principalTable: "AspNetUsers",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateTable(
            name: "AspNetUserRoles",
            columns: table => new
            {
                UserId = table.Column<string>(type: "nvarchar(450)", nullable: false),
                RoleId = table.Column<string>(type: "nvarchar(450)", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_AspNetUserRoles", x => new { x.UserId, x.RoleId });
                table.ForeignKey(
                    name: "FK_AspNetUserRoles_AspNetRoles_RoleId",
                    column: x => x.RoleId,
                    principalTable: "AspNetRoles",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
                table.ForeignKey(
                    name: "FK_AspNetUserRoles_AspNetUsers_UserId",
                    column: x => x.UserId,
                    principalTable: "AspNetUsers",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateTable(
            name: "AspNetUserTokens",
            columns: table => new
            {
                UserId = table.Column<string>(type: "nvarchar(450)", nullable: false),
                LoginProvider = table.Column<string>(type: "nvarchar(450)", nullable: false),
                Name = table.Column<string>(type: "nvarchar(450)", nullable: false),
                Value = table.Column<string>(type: "nvarchar(max)", nullable: true)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_AspNetUserTokens", x => new { x.UserId, x.LoginProvider, x.Name });
                table.ForeignKey(
                    name: "FK_AspNetUserTokens_AspNetUsers_UserId",
                    column: x => x.UserId,
                    principalTable: "AspNetUsers",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateTable(
            name: "Halls",
            columns: table => new
            {
                Id = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: false),
                FloorId = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: true),
                NameEn = table.Column<string>(type: "nvarchar(120)", maxLength: 120, nullable: false),
                NameAr = table.Column<string>(type: "nvarchar(120)", maxLength: 120, nullable: false),
                DescriptionEn = table.Column<string>(type: "nvarchar(2000)", maxLength: 2000, nullable: false),
                DescriptionAr = table.Column<string>(type: "nvarchar(2000)", maxLength: 2000, nullable: false),
                Verified = table.Column<bool>(type: "bit", nullable: false),
                XM = table.Column<double>(type: "float", nullable: true),
                YM = table.Column<double>(type: "float", nullable: true),
                WidthM = table.Column<double>(type: "float", nullable: true),
                HeightM = table.Column<double>(type: "float", nullable: true),
                WheelchairAccessible = table.Column<bool>(type: "bit", nullable: true),
                QrCode = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: true)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_Halls", x => x.Id);
                table.ForeignKey(
                    name: "FK_Halls_Floors_FloorId",
                    column: x => x.FloorId,
                    principalTable: "Floors",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.SetNull);
            });

        migrationBuilder.CreateTable(
            name: "Donations",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                VisitSessionId = table.Column<Guid>(type: "uniqueidentifier", nullable: true),
                AmountEgp = table.Column<int>(type: "int", nullable: false),
                Currency = table.Column<string>(type: "nvarchar(3)", maxLength: 3, nullable: false),
                Purpose = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: false),
                PaymentStatus = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: false),
                IsSandbox = table.Column<bool>(type: "bit", nullable: false),
                Provider = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: false),
                ProviderReference = table.Column<string>(type: "nvarchar(100)", maxLength: 100, nullable: true),
                CheckoutUrl = table.Column<string>(type: "nvarchar(2000)", maxLength: 2000, nullable: true),
                FailureReason = table.Column<string>(type: "nvarchar(200)", maxLength: 200, nullable: true),
                ConfirmedAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                CreatedAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false),
                UpdatedAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_Donations", x => x.Id);
                table.CheckConstraint("CK_Donations_Amount", "[AmountEgp] BETWEEN 1 AND 1000000");
                table.CheckConstraint("CK_Donations_Purpose", "[Purpose] IN ('heritage_preservation', 'education', 'conservation')");
                table.ForeignKey(
                    name: "FK_Donations_VisitSessions_VisitSessionId",
                    column: x => x.VisitSessionId,
                    principalTable: "VisitSessions",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.SetNull);
            });

        migrationBuilder.CreateTable(
            name: "Journeys",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                VisitSessionId = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                Title = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: false),
                DurationMinutes = table.Column<int>(type: "int", nullable: false),
                ArtifactIdsJson = table.Column<string>(type: "nvarchar(max)", nullable: false),
                InterestsJson = table.Column<string>(type: "nvarchar(max)", nullable: false),
                CompletedIdsJson = table.Column<string>(type: "nvarchar(max)", nullable: false),
                StartedAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                CompletedAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: true),
                UpdatedAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_Journeys", x => x.Id);
                table.CheckConstraint("CK_Journeys_Duration", "[DurationMinutes] BETWEEN 10 AND 480");
                table.ForeignKey(
                    name: "FK_Journeys_VisitSessions_VisitSessionId",
                    column: x => x.VisitSessionId,
                    principalTable: "VisitSessions",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateTable(
            name: "Artifacts",
            columns: table => new
            {
                Id = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: false),
                NameEn = table.Column<string>(type: "nvarchar(200)", maxLength: 200, nullable: false),
                NameAr = table.Column<string>(type: "nvarchar(200)", maxLength: 200, nullable: false),
                CategoryId = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: false),
                PeriodEn = table.Column<string>(type: "nvarchar(200)", maxLength: 200, nullable: false),
                PeriodAr = table.Column<string>(type: "nvarchar(200)", maxLength: 200, nullable: false),
                SummaryEn = table.Column<string>(type: "nvarchar(1000)", maxLength: 1000, nullable: false),
                SummaryAr = table.Column<string>(type: "nvarchar(1000)", maxLength: 1000, nullable: false),
                DescriptionEn = table.Column<string>(type: "nvarchar(max)", nullable: false),
                DescriptionAr = table.Column<string>(type: "nvarchar(max)", nullable: false),
                DiscoveryEn = table.Column<string>(type: "nvarchar(1000)", maxLength: 1000, nullable: false),
                DiscoveryAr = table.Column<string>(type: "nvarchar(1000)", maxLength: 1000, nullable: false),
                LocationEn = table.Column<string>(type: "nvarchar(1000)", maxLength: 1000, nullable: false),
                LocationAr = table.Column<string>(type: "nvarchar(1000)", maxLength: 1000, nullable: false),
                ImageUrl = table.Column<string>(type: "nvarchar(1000)", maxLength: 1000, nullable: true),
                ModelUrl = table.Column<string>(type: "nvarchar(1000)", maxLength: 1000, nullable: true),
                SourceUrl = table.Column<string>(type: "nvarchar(1000)", maxLength: 1000, nullable: true),
                VerificationStatus = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: false),
                IsDemo = table.Column<bool>(type: "bit", nullable: false),
                QrCode = table.Column<string>(type: "nvarchar(40)", maxLength: 40, nullable: true),
                Featured = table.Column<bool>(type: "bit", nullable: false),
                SortOrder = table.Column<int>(type: "int", nullable: false),
                HallId = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: true),
                LocationVerified = table.Column<bool>(type: "bit", nullable: false),
                CreatedAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false),
                UpdatedAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_Artifacts", x => x.Id);
                table.ForeignKey(
                    name: "FK_Artifacts_Categories_CategoryId",
                    column: x => x.CategoryId,
                    principalTable: "Categories",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Restrict);
                table.ForeignKey(
                    name: "FK_Artifacts_Halls_HallId",
                    column: x => x.HallId,
                    principalTable: "Halls",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.SetNull);
            });

        migrationBuilder.CreateTable(
            name: "HallConnections",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                FromHallId = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: false),
                ToHallId = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: false),
                DistanceM = table.Column<double>(type: "float", nullable: true),
                ConnectionType = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: false),
                WheelchairAccessible = table.Column<bool>(type: "bit", nullable: false),
                Bidirectional = table.Column<bool>(type: "bit", nullable: false),
                Verified = table.Column<bool>(type: "bit", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_HallConnections", x => x.Id);
                table.CheckConstraint("CK_HallConnections_Distance", "[DistanceM] IS NULL OR [DistanceM] > 0");
                table.CheckConstraint("CK_HallConnections_Distinct", "[FromHallId] <> [ToHallId]");
                table.CheckConstraint("CK_HallConnections_Type", "[ConnectionType] IN ('walkway', 'stairs', 'elevator', 'ramp', 'escalator')");
                table.ForeignKey(
                    name: "FK_HallConnections_Halls_FromHallId",
                    column: x => x.FromHallId,
                    principalTable: "Halls",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Restrict);
                table.ForeignKey(
                    name: "FK_HallConnections_Halls_ToHallId",
                    column: x => x.ToHallId,
                    principalTable: "Halls",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Restrict);
            });

        migrationBuilder.CreateTable(
            name: "AudioGuides",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                ArtifactId = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: false),
                Language = table.Column<string>(type: "nvarchar(2)", maxLength: 2, nullable: false),
                AudioUrl = table.Column<string>(type: "nvarchar(1000)", maxLength: 1000, nullable: true),
                Transcript = table.Column<string>(type: "nvarchar(max)", nullable: false),
                Verified = table.Column<bool>(type: "bit", nullable: false),
                DurationSeconds = table.Column<int>(type: "int", nullable: true)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_AudioGuides", x => x.Id);
                table.CheckConstraint("CK_AudioGuides_Language", "[Language] IN ('ar', 'en')");
                table.ForeignKey(
                    name: "FK_AudioGuides_Artifacts_ArtifactId",
                    column: x => x.ArtifactId,
                    principalTable: "Artifacts",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateTable(
            name: "Favorites",
            columns: table => new
            {
                VisitSessionId = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                ArtifactId = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: false),
                CreatedAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_Favorites", x => new { x.VisitSessionId, x.ArtifactId });
                table.ForeignKey(
                    name: "FK_Favorites_Artifacts_ArtifactId",
                    column: x => x.ArtifactId,
                    principalTable: "Artifacts",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
                table.ForeignKey(
                    name: "FK_Favorites_VisitSessions_VisitSessionId",
                    column: x => x.VisitSessionId,
                    principalTable: "VisitSessions",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateTable(
            name: "VisitedArtifacts",
            columns: table => new
            {
                VisitSessionId = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                ArtifactId = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: false),
                VisitedAt = table.Column<DateTimeOffset>(type: "datetimeoffset", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_VisitedArtifacts", x => new { x.VisitSessionId, x.ArtifactId });
                table.ForeignKey(
                    name: "FK_VisitedArtifacts_Artifacts_ArtifactId",
                    column: x => x.ArtifactId,
                    principalTable: "Artifacts",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
                table.ForeignKey(
                    name: "FK_VisitedArtifacts_VisitSessions_VisitSessionId",
                    column: x => x.VisitSessionId,
                    principalTable: "VisitSessions",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateIndex(
            name: "IX_AccessCodes_CodeHash",
            table: "AccessCodes",
            column: "CodeHash",
            unique: true);

        migrationBuilder.CreateIndex(
            name: "IX_AccessCodes_CreatedAt",
            table: "AccessCodes",
            column: "CreatedAt");

        migrationBuilder.CreateIndex(
            name: "IX_AccessEvents_ClientFingerprint_CreatedAt",
            table: "AccessEvents",
            columns: new[] { "ClientFingerprint", "CreatedAt" });

        migrationBuilder.CreateIndex(
            name: "IX_AccessEvents_CreatedAt",
            table: "AccessEvents",
            column: "CreatedAt");

        migrationBuilder.CreateIndex(
            name: "IX_Artifacts_CategoryId",
            table: "Artifacts",
            column: "CategoryId");

        migrationBuilder.CreateIndex(
            name: "IX_Artifacts_Featured",
            table: "Artifacts",
            column: "Featured");

        migrationBuilder.CreateIndex(
            name: "IX_Artifacts_HallId",
            table: "Artifacts",
            column: "HallId");

        migrationBuilder.CreateIndex(
            name: "IX_Artifacts_QrCode",
            table: "Artifacts",
            column: "QrCode",
            unique: true,
            filter: "[QrCode] IS NOT NULL");

        migrationBuilder.CreateIndex(
            name: "IX_AspNetRoleClaims_RoleId",
            table: "AspNetRoleClaims",
            column: "RoleId");

        migrationBuilder.CreateIndex(
            name: "RoleNameIndex",
            table: "AspNetRoles",
            column: "NormalizedName",
            unique: true,
            filter: "[NormalizedName] IS NOT NULL");

        migrationBuilder.CreateIndex(
            name: "IX_AspNetUserClaims_UserId",
            table: "AspNetUserClaims",
            column: "UserId");

        migrationBuilder.CreateIndex(
            name: "IX_AspNetUserLogins_UserId",
            table: "AspNetUserLogins",
            column: "UserId");

        migrationBuilder.CreateIndex(
            name: "IX_AspNetUserRoles_RoleId",
            table: "AspNetUserRoles",
            column: "RoleId");

        migrationBuilder.CreateIndex(
            name: "EmailIndex",
            table: "AspNetUsers",
            column: "NormalizedEmail");

        migrationBuilder.CreateIndex(
            name: "UserNameIndex",
            table: "AspNetUsers",
            column: "NormalizedUserName",
            unique: true,
            filter: "[NormalizedUserName] IS NOT NULL");

        migrationBuilder.CreateIndex(
            name: "IX_AudioGuides_ArtifactId_Language",
            table: "AudioGuides",
            columns: new[] { "ArtifactId", "Language" },
            unique: true);

        migrationBuilder.CreateIndex(
            name: "IX_Donations_Provider_ProviderReference",
            table: "Donations",
            columns: new[] { "Provider", "ProviderReference" },
            unique: true,
            filter: "[ProviderReference] IS NOT NULL");

        migrationBuilder.CreateIndex(
            name: "IX_Donations_VisitSessionId_CreatedAt",
            table: "Donations",
            columns: new[] { "VisitSessionId", "CreatedAt" });

        migrationBuilder.CreateIndex(
            name: "IX_Favorites_ArtifactId",
            table: "Favorites",
            column: "ArtifactId");

        migrationBuilder.CreateIndex(
            name: "IX_HallConnections_FromHallId_ToHallId",
            table: "HallConnections",
            columns: new[] { "FromHallId", "ToHallId" },
            unique: true);

        migrationBuilder.CreateIndex(
            name: "IX_HallConnections_ToHallId",
            table: "HallConnections",
            column: "ToHallId");

        migrationBuilder.CreateIndex(
            name: "IX_Halls_FloorId",
            table: "Halls",
            column: "FloorId");

        migrationBuilder.CreateIndex(
            name: "IX_Halls_QrCode",
            table: "Halls",
            column: "QrCode",
            unique: true,
            filter: "[QrCode] IS NOT NULL");

        migrationBuilder.CreateIndex(
            name: "IX_Journeys_VisitSessionId",
            table: "Journeys",
            column: "VisitSessionId");

        migrationBuilder.CreateIndex(
            name: "IX_Notifications_PublishedAt",
            table: "Notifications",
            column: "PublishedAt");

        migrationBuilder.CreateIndex(
            name: "IX_VisitedArtifacts_ArtifactId",
            table: "VisitedArtifacts",
            column: "ArtifactId");

        migrationBuilder.CreateIndex(
            name: "IX_VisitSessions_AccessCodeId",
            table: "VisitSessions",
            column: "AccessCodeId");

        migrationBuilder.CreateIndex(
            name: "IX_VisitSessions_TokenHash",
            table: "VisitSessions",
            column: "TokenHash",
            unique: true);
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropTable(
            name: "AccessEvents");

        migrationBuilder.DropTable(
            name: "AspNetRoleClaims");

        migrationBuilder.DropTable(
            name: "AspNetUserClaims");

        migrationBuilder.DropTable(
            name: "AspNetUserLogins");

        migrationBuilder.DropTable(
            name: "AspNetUserRoles");

        migrationBuilder.DropTable(
            name: "AspNetUserTokens");

        migrationBuilder.DropTable(
            name: "AudioGuides");

        migrationBuilder.DropTable(
            name: "Donations");

        migrationBuilder.DropTable(
            name: "Favorites");

        migrationBuilder.DropTable(
            name: "HallConnections");

        migrationBuilder.DropTable(
            name: "Journeys");

        migrationBuilder.DropTable(
            name: "Notifications");

        migrationBuilder.DropTable(
            name: "VisitedArtifacts");

        migrationBuilder.DropTable(
            name: "AspNetRoles");

        migrationBuilder.DropTable(
            name: "AspNetUsers");

        migrationBuilder.DropTable(
            name: "Artifacts");

        migrationBuilder.DropTable(
            name: "VisitSessions");

        migrationBuilder.DropTable(
            name: "Categories");

        migrationBuilder.DropTable(
            name: "Halls");

        migrationBuilder.DropTable(
            name: "AccessCodes");

        migrationBuilder.DropTable(
            name: "Floors");
    }
}
