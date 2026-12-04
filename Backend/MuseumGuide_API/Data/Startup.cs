using MuseumGuide_API.Infrastructure;
using MuseumGuide_API.Models;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace MuseumGuide_API.Data
{
    public static class Startup
    {
        /// <summary>Migrations (optional), roles, catalog seed and the first admin account.</summary>
        public static async Task InitializeAsync(WebApplication app)
        {
            using var scope = app.Services.CreateScope();
            var sp = scope.ServiceProvider;
            var db = sp.GetRequiredService<AppDbContext>();
            var logger = sp.GetRequiredService<ILoggerFactory>().CreateLogger("Startup");

            if (app.Configuration.GetValue("Database:ApplyMigrationsOnStartup", false))
            {
                logger.LogInformation("Applying pending database migrations");
                await db.Database.MigrateAsync();
            }

            try
            {
                var roles = sp.GetRequiredService<RoleManager<IdentityRole>>();
                foreach (var role in Roles.All)
                    if (!await roles.RoleExistsAsync(role)) await roles.CreateAsync(new IdentityRole(role));

                await CatalogSeed.EnsureAsync(db);
                await EnsureAdminAsync(sp, logger);
            }
            catch (Exception ex)
            {
                logger.LogError(ex, "Initialisation failed. Has the database been migrated? Run: dotnet ef database update");
            }
        }

        private static async Task EnsureAdminAsync(IServiceProvider sp, ILogger logger)
        {
            var opts = sp.GetRequiredService<IOptions<BootstrapOptions>>().Value;
            var users = sp.GetRequiredService<UserManager<ApplicationUser>>();
            if ((await users.GetUsersInRoleAsync(Roles.Admin)).Count > 0) return;
            if (string.IsNullOrWhiteSpace(opts.AdminEmail) || string.IsNullOrWhiteSpace(opts.AdminPassword))
            {
                logger.LogWarning("No admin account exists. Run run\\setup-once.ps1 (or set Bootstrap:AdminEmail / Bootstrap:AdminPassword) to create one.");
                return;
            }
            var user = new ApplicationUser
            {
                UserName = opts.AdminEmail.Trim(),
                Email = opts.AdminEmail.Trim(),
                EmailConfirmed = true,
                FullName = opts.AdminName,
                CreatedAt = DateTimeOffset.UtcNow,
            };
            var result = await users.CreateAsync(user, opts.AdminPassword);
            if (!result.Succeeded)
            {
                logger.LogError("Could not create the admin account: {Errors}", string.Join("; ", result.Errors.Select(e => e.Description)));
                return;
            }
            await users.AddToRoleAsync(user, Roles.Admin);
            logger.LogInformation("Created the first admin account {Email}", user.Email);
        }
    }

    /// <summary>
    /// The guide's starting catalog: 4 collections and 5 preview artifacts, carried over word for word
    /// from the original project. All entries are unverified or illustrative until staff verify them.
    /// Images are bundled in the mobile app, so ImageUrl stays empty here.
    /// </summary>
    public static class CatalogSeed
    {
        private const string DefaultReference = "https://egyptianmuseumcairo.eg/artefacts/";

        public static async Task EnsureAsync(AppDbContext db)
        {
            if (!await db.Categories.AnyAsync())
            {
                db.Categories.AddRange(
                    new Category { Id = "pharaohs", NameEn = "Pharaohs", NameAr = "الفراعنة", SortOrder = 0 },
                    new Category { Id = "gods", NameEn = "Gods & Goddesses", NameAr = "الآلهة", SortOrder = 1 },
                    new Category { Id = "treasures", NameEn = "Treasures", NameAr = "الكنوز", SortOrder = 2 },
                    new Category { Id = "tombs", NameEn = "Tombs", NameAr = "المقابر", SortOrder = 3 });
                await db.SaveChangesAsync();
            }
            if (await db.Artifacts.AnyAsync()) return;
            var now = DateTimeOffset.UtcNow;
            db.Artifacts.AddRange(
                new Artifact
                {
                    Id = "tutankhamun-mask", CategoryId = "treasures", SortOrder = 0, Featured = true,
                    NameEn = "Funerary Mask of Tutankhamun", NameAr = "قناع توت عنخ آمون الجنائزي",
                    PeriodEn = "New Kingdom · 18th Dynasty", PeriodAr = "الدولة الحديثة · الأسرة 18",
                    SummaryEn = "A celebrated royal funerary mask from the tomb of Tutankhamun.",
                    SummaryAr = "قناع جنائزي ملكي شهير من مقبرة توت عنخ آمون.",
                    DescriptionEn = "This iconic mask is associated with the burial of Tutankhamun, whose tomb was discovered in 1922. This guide entry is a preview; the displayed image is an illustrative rendering rather than a museum photograph.",
                    DescriptionAr = "يرتبط هذا القناع الشهير بدفن توت عنخ آمون، الذي اكتُشفت مقبرته عام 1922. هذا المحتوى تجريبي، والصورة المعروضة تصوير توضيحي وليست صورة متحفية.",
                    DiscoveryEn = "Tomb of Tutankhamun, Valley of the Kings · 1922", DiscoveryAr = "مقبرة توت عنخ آمون، وادي الملوك · 1922",
                    LocationEn = "Current display location not verified for this guide.", LocationAr = "موقع العرض الحالي غير موثق في هذا الدليل.",
                    SourceUrl = "https://egyptianmuseumcairo.eg/on-the-100th-anniversary-of-the-discovery-of-king-tutankhamuns-tomb-the-opening-of-an-exhibition-entitled-100-years-of-discovery-tutankhamun-and-his-family/",
                    VerificationStatus = VerificationStatus.Unverified, CreatedAt = now, UpdatedAt = now,
                },
                new Artifact
                {
                    Id = "rosetta-stone", CategoryId = "pharaohs", SortOrder = 1, Featured = true,
                    NameEn = "Rosetta Stone", NameAr = "حجر رشيد",
                    PeriodEn = "Ptolemaic Period · 196 BCE", PeriodAr = "العصر البطلمي · 196 ق.م",
                    SummaryEn = "A trilingual decree that helped scholars decipher hieroglyphs.",
                    SummaryAr = "مرسوم بثلاثة أنظمة كتابة ساعد الباحثين على قراءة الهيروغليفية.",
                    DescriptionEn = "The Rosetta Stone carries a decree in hieroglyphic, Demotic, and Greek scripts. It became a key to understanding ancient Egyptian hieroglyphs. This preview entry does not claim the stone is currently displayed in Cairo.",
                    DescriptionAr = "يحمل حجر رشيد مرسوماً بالهيروغليفية والديموطيقية واليونانية، وكان مفتاحاً لفهم الكتابة المصرية القديمة. لا يدّعي هذا المحتوى التجريبي أن الحجر معروض حالياً في القاهرة.",
                    DiscoveryEn = "Found near Rashid (Rosetta) · 1799", DiscoveryAr = "عُثر عليه قرب رشيد · 1799",
                    LocationEn = "Not verified for this guide.", LocationAr = "غير موثق لهذا الدليل.",
                    SourceUrl = "https://www.britishmuseum.org/collection/object/Y_EA24",
                    VerificationStatus = VerificationStatus.Unverified, CreatedAt = now, UpdatedAt = now,
                },
                new Artifact
                {
                    Id = "narmer-palette", CategoryId = "pharaohs", SortOrder = 2, Featured = true,
                    NameEn = "Narmer Palette", NameAr = "لوحة نارمر",
                    PeriodEn = "Early Dynastic Period · c. 3100 BCE", PeriodAr = "عصر الأسرات المبكر · نحو 3100 ق.م",
                    SummaryEn = "A ceremonial palette often linked with the early unification of Egypt.",
                    SummaryAr = "لوحة احتفالية ترتبط غالباً ببدايات توحيد مصر.",
                    DescriptionEn = "The Narmer Palette is an important early dynastic monument. Egyptian Museum Cairo describes Narmer in its official historical timeline. This guide entry and image are illustrative preview content.",
                    DescriptionAr = "تُعد لوحة نارمر أثراً مهماً من بدايات عصر الأسرات. وتذكر صفحة الخط الزمني الرسمية للمتحف المصري بالقاهرة نارمر. هذا المحتوى والصورة توضيحيان ضمن المعاينة.",
                    DiscoveryEn = "Hierakonpolis · discovery date not specified here", DiscoveryAr = "هيراكونبوليس · تاريخ الاكتشاف غير محدد هنا",
                    LocationEn = "Current display location not verified for this guide.", LocationAr = "موقع العرض الحالي غير موثق في هذا الدليل.",
                    SourceUrl = "https://egyptianmuseumcairo.eg/historical-timeline/",
                    VerificationStatus = VerificationStatus.Unverified, CreatedAt = now, UpdatedAt = now,
                },
                new Artifact
                {
                    Id = "bastet-cat", CategoryId = "gods", SortOrder = 3,
                    NameEn = "Seated Cat Statue · Illustrative", NameAr = "تمثال القطة الجالسة · توضيحي",
                    PeriodEn = "Late Period · illustrative entry", PeriodAr = "العصر المتأخر · مدخل توضيحي",
                    SummaryEn = "An illustrative example of a bronze cat image associated with Bastet.",
                    SummaryAr = "مثال توضيحي لصورة قطة برونزية مرتبطة بالمعبودة باستت.",
                    DescriptionEn = "This is a general educational illustration, not an identified catalogued object or verified photograph from the Egyptian Museum. Artifact-specific dates, discovery details, and location have not been assigned.",
                    DescriptionAr = "هذا رسم تعليمي عام وليس قطعة محددة من سجل متحفي أو صورة موثقة من المتحف المصري. لم تُحدد له تواريخ أو تفاصيل اكتشاف أو موقع.",
                    DiscoveryEn = "Not provided", DiscoveryAr = "غير متوفر",
                    LocationEn = "Not verified for this guide.", LocationAr = "غير موثق لهذا الدليل.",
                    SourceUrl = DefaultReference,
                    VerificationStatus = VerificationStatus.Illustrative, CreatedAt = now, UpdatedAt = now,
                },
                new Artifact
                {
                    Id = "valley-tomb-painting", CategoryId = "tombs", SortOrder = 4,
                    NameEn = "Painted Tomb Panel · Illustrative", NameAr = "لوحة مقبرة ملونة · توضيحية",
                    PeriodEn = "New Kingdom · illustrative entry", PeriodAr = "الدولة الحديثة · مدخل توضيحي",
                    SummaryEn = "A teaching image of painted tomb art and offerings for the afterlife.",
                    SummaryAr = "صورة تعليمية لفن المقابر الملون وقرابين العالم الآخر.",
                    DescriptionEn = "An illustrative educational panel inspired by ancient Egyptian tomb painting. It is not a catalogued museum object, and no specific discovery or gallery information is claimed.",
                    DescriptionAr = "لوحة تعليمية توضيحية مستوحاة من رسوم المقابر المصرية القديمة. ليست قطعة متحفية مسجلة، ولا تتضمن ادعاءً بمكان اكتشاف أو قاعة محددة.",
                    DiscoveryEn = "Not provided", DiscoveryAr = "غير متوفر",
                    LocationEn = "Not verified for this guide.", LocationAr = "غير موثق لهذا الدليل.",
                    SourceUrl = DefaultReference,
                    VerificationStatus = VerificationStatus.Illustrative, CreatedAt = now, UpdatedAt = now,
                });
            await db.SaveChangesAsync();
        }
    }
}
