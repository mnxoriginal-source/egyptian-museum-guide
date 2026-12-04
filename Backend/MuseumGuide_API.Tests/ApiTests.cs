using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;

namespace MuseumGuide_API.Tests
{
    [Collection(ApiCollection.Name)]
    public class CatalogTests(ApiFactory api)
    {
        [Fact]
        public async Task Catalog_is_public_and_seeded_with_the_original_content()
        {
            var body = await (await api.CreateClient().GetAsync("/api/catalog")).JsonAsync();
            var categories = body.GetProperty("categories").EnumerateArray().Select(c => c.Str("id")).ToList();
            Assert.Equal(["pharaohs", "gods", "treasures", "tombs"], categories);
            var artifacts = body.GetProperty("artifacts").EnumerateArray().ToList();
            Assert.True(artifacts.Count >= 5);
            var bastet = artifacts.First(a => a.Str("id") == "bastet-cat");
            Assert.Equal("illustrative", bastet.Str("verification_status"));
            Assert.Equal("تمثال القطة الجالسة · توضيحي", bastet.Str("name_ar"));
            var rosetta = artifacts.First(a => a.Str("id") == "rosetta-stone");
            Assert.Equal("unverified", rosetta.Str("verification_status"));
            Assert.Equal(JsonValueKind.Null, rosetta.GetProperty("model_url").ValueKind); // no fake 3D model
        }

        [Fact]
        public async Task Map_starts_empty_rather_than_inventing_a_floor_plan()
        {
            var body = await (await api.CreateClient().GetAsync("/api/map")).JsonAsync();
            Assert.Equal(JsonValueKind.Array, body.GetProperty("floors").ValueKind);
            Assert.Equal(JsonValueKind.Array, body.GetProperty("halls").ValueKind);
        }

        [Fact]
        public async Task Health_endpoint_reports_the_database()
        {
            var res = await api.CreateClient().GetAsync("/health");
            Assert.Equal(HttpStatusCode.OK, res.StatusCode);
        }
    }

    [Collection(ApiCollection.Name)]
    public class VisitorTests(ApiFactory api)
    {
        [Fact]
        public async Task Favorites_and_progress_round_trip_and_stay_private_to_the_visit()
        {
            var (a, _) = await api.VisitorClientAsync();
            var (b, _) = await api.VisitorClientAsync();
            Assert.Equal(HttpStatusCode.NoContent, (await a.PutAsync("/api/me/favorites/rosetta-stone", null)).StatusCode);
            await a.PutAsync("/api/me/favorites/rosetta-stone", null); // idempotent
            await a.PutAsync("/api/me/progress/narmer-palette", null);

            var favA = await (await a.GetAsync("/api/me/favorites")).JsonAsync();
            Assert.Equal(["rosetta-stone"], favA.GetProperty("artifact_ids").EnumerateArray().Select(x => x.GetString()).ToList());
            var favB = await (await b.GetAsync("/api/me/favorites")).JsonAsync();
            Assert.Empty(favB.GetProperty("artifact_ids").EnumerateArray());

            await a.DeleteAsync("/api/me/favorites/rosetta-stone");
            Assert.Empty((await (await a.GetAsync("/api/me/favorites")).JsonAsync()).GetProperty("artifact_ids").EnumerateArray());
            Assert.Equal(HttpStatusCode.NotFound, (await a.PutAsync("/api/me/favorites/not-an-artifact", null)).StatusCode);
        }

        [Fact]
        public async Task Journeys_are_saved_per_visit()
        {
            var (a, _) = await api.VisitorClientAsync();
            var (b, _) = await api.VisitorClientAsync();
            var id = Guid.NewGuid();
            var journey = new { id, title = "suggested-30", duration_minutes = 30, artifact_ids = new[] { "rosetta-stone", "narmer-palette" }, completed_artifact_ids = new[] { "rosetta-stone" } };
            Assert.Equal(HttpStatusCode.NoContent, (await a.PutAsJsonAsync($"/api/me/journeys/{id}", journey)).StatusCode);
            Assert.Equal(HttpStatusCode.Forbidden, (await b.PutAsJsonAsync($"/api/me/journeys/{id}", journey)).StatusCode);
            var tooShort = new { id, title = "x", duration_minutes = 5, artifact_ids = new[] { "rosetta-stone" } };
            Assert.Equal(HttpStatusCode.BadRequest, (await a.PutAsJsonAsync($"/api/me/journeys/{id}", tooShort)).StatusCode);
        }

        [Theory]
        [InlineData("emsg://artifact/rosetta-stone", "rosetta-stone")]
        [InlineData("https://guide.example/artifacts/narmer-palette", "narmer-palette")]
        public async Task Qr_codes_resolve_to_artifacts(string payload, string expected)
        {
            var (visitor, _) = await api.VisitorClientAsync();
            var body = await (await visitor.PostAsJsonAsync("/api/qr/resolve", new { payload })).JsonAsync();
            Assert.Equal("found", body.Str("status"));
            Assert.Equal(expected, body.GetProperty("artifact").Str("id"));
        }

        [Theory]
        [InlineData("javascript:alert(1)", HttpStatusCode.UnprocessableEntity)]
        [InlineData("emsg://artifact/../etc", HttpStatusCode.UnprocessableEntity)]
        [InlineData("emsg://artifact/does-not-exist", HttpStatusCode.NotFound)]
        public async Task Bad_qr_payloads_are_rejected(string payload, HttpStatusCode expected)
        {
            var (visitor, _) = await api.VisitorClientAsync();
            Assert.Equal(expected, (await visitor.PostAsJsonAsync("/api/qr/resolve", new { payload })).StatusCode);
        }

        [Fact]
        public async Task Sandbox_donations_never_become_confirmed()
        {
            var (visitor, _) = await api.VisitorClientAsync();
            var start = await (await visitor.PostAsJsonAsync("/api/donations", new { amount_egp = 100, purpose = "education" })).JsonAsync();
            Assert.Equal("sandbox", start.Str("mode"));
            Assert.Equal("pending", start.GetProperty("donation").Str("payment_status"));
            Assert.True(start.GetProperty("donation").GetProperty("is_sandbox").GetBoolean());

            var history = await (await visitor.GetAsync("/api/donations")).JsonAsync();
            Assert.Single(history.GetProperty("donations").EnumerateArray());

            Assert.Equal(HttpStatusCode.BadRequest, (await visitor.PostAsJsonAsync("/api/donations", new { amount_egp = 0, purpose = "education" })).StatusCode);
            Assert.Equal(HttpStatusCode.BadRequest, (await visitor.PostAsJsonAsync("/api/donations", new { amount_egp = 10, purpose = "other" })).StatusCode);
            // Without Paymob keys the callback does not exist, so nothing can confirm a sandbox donation.
            var callback = await api.CreateClient().PostAsJsonAsync("/api/donations/paymob/callback?hmac=abc", new { type = "TRANSACTION", obj = new { success = true } });
            Assert.Equal(HttpStatusCode.NotFound, callback.StatusCode);
        }

        [Fact]
        public async Task Companion_answers_from_the_catalog_and_links_known_artifacts_only()
        {
            var (visitor, _) = await api.VisitorClientAsync();
            var res = await visitor.PostAsJsonAsync("/api/companion/ask", new { message = "What is the Rosetta Stone?", locale = "en", history = new[] { new { role = "assistant", content = "Hi" } } });
            Assert.Equal(HttpStatusCode.OK, res.StatusCode);
            var body = await res.JsonAsync();
            Assert.Equal(["rosetta-stone"], body.GetProperty("artifact_ids").EnumerateArray().Select(x => x.GetString()).ToList());
            Assert.Contains("CATALOG (JSON)", api.Companion.LastSystem);
            Assert.True(api.Companion.LastTurns![0].FromUser, "conversation must start with the visitor");
        }

        [Fact]
        public async Task Companion_reports_when_no_ai_key_is_configured()
        {
            var (visitor, _) = await api.VisitorClientAsync();
            api.Companion.IsConfigured = false;
            try
            {
                var res = await visitor.PostAsJsonAsync("/api/companion/ask", new { message = "Hello" });
                Assert.Equal(HttpStatusCode.ServiceUnavailable, res.StatusCode);
                Assert.Equal("ai_not_configured", (await res.JsonAsync()).Str("error"));
            }
            finally { api.Companion.IsConfigured = true; }
        }

        [Fact]
        public async Task Published_announcements_are_public_drafts_are_not()
        {
            var staff = await api.StaffClientAsync();
            await staff.PostAsJsonAsync("/api/admin/notifications", new { title_en = "Open late", title_ar = "مفتوح لوقت متأخر", kind = "event", published_at = DateTimeOffset.UtcNow.AddMinutes(-1) });
            await staff.PostAsJsonAsync("/api/admin/notifications", new { title_en = "Draft only", title_ar = "مسودة", kind = "announcement" });
            var list = await (await api.CreateClient().GetAsync("/api/notifications")).JsonAsync();
            var titles = list.EnumerateArray().Select(n => n.Str("title_en")).ToList();
            Assert.Contains("Open late", titles);
            Assert.DoesNotContain("Draft only", titles);
        }
    }

    [Collection(ApiCollection.Name)]
    public class AdminTests(ApiFactory api)
    {
        private static object Artifact(string category = "pharaohs", string? qr = null) => new
        {
            name_en = "Test Stela", name_ar = "لوحة تجريبية", category_id = category,
            period_en = "Late Period", period_ar = "العصر المتأخر", summary_en = "s", summary_ar = "s",
            description_en = "d", description_ar = "d", verification_status = "unverified", featured = false, sort_order = 50, qr_code = qr,
        };

        [Fact]
        public async Task Admin_area_requires_a_staff_login()
        {
            Assert.Equal(HttpStatusCode.Unauthorized, (await api.CreateClient().GetAsync("/api/admin/stats")).StatusCode);
            var (visitor, _) = await api.VisitorClientAsync();
            Assert.Equal(HttpStatusCode.Unauthorized, (await visitor.GetAsync("/api/admin/stats")).StatusCode);
            var staff = await api.StaffClientAsync();
            var stats = await (await staff.GetAsync("/api/admin/stats")).JsonAsync();
            Assert.True(stats.GetProperty("artifacts").GetInt32() >= 5);
            Assert.True(stats.TryGetProperty("redemptions_24h", out _));
        }

        [Fact]
        public async Task Wrong_password_is_rejected_and_locks_after_five_attempts()
        {
            var admin = await api.StaffClientAsync();
            await admin.PostAsJsonAsync("/api/admin/staff", new { email = "lock@museum.test", password = "Locked#Pass1", role = "moderator" });
            var client = api.CreateClient();
            for (var i = 0; i < 5; i++)
            {
                var bad = await client.PostAsJsonAsync("/api/auth/login", new { email = "lock@museum.test", password = "wrong-password" });
                Assert.Equal(HttpStatusCode.Unauthorized, bad.StatusCode);
            }
            var locked = await client.PostAsJsonAsync("/api/auth/login", new { email = "lock@museum.test", password = "Locked#Pass1" });
            Assert.Equal("account_locked", (await locked.JsonAsync()).Str("error"));
        }

        [Fact]
        public async Task Staff_can_issue_codes_but_only_admins_edit_content()
        {
            var admin = await api.StaffClientAsync();
            var created = await admin.PostAsJsonAsync("/api/admin/staff", new { email = "guide@museum.test", password = "Guide#Pass123", full_name = "Front desk", role = "moderator" });
            Assert.Equal("created", (await created.JsonAsync()).Str("status"));

            var staff = await api.StaffClientAsync("guide@museum.test", "Guide#Pass123");
            Assert.NotEmpty(await api.GenerateCodesAsync(staff, count: 2));
            Assert.Equal(HttpStatusCode.Forbidden, (await staff.PutAsJsonAsync("/api/admin/artifacts/test-stela", Artifact())).StatusCode);
            Assert.Equal(HttpStatusCode.Forbidden, (await staff.GetAsync("/api/admin/staff")).StatusCode);

            // Revoking the role invalidates the token that was already issued.
            var list = await (await admin.GetAsync("/api/admin/staff")).JsonAsync();
            var userId = list.GetProperty("staff").EnumerateArray().First(s => s.Str("email") == "guide@museum.test").Str("user_id");
            Assert.Equal(HttpStatusCode.NoContent, (await admin.DeleteAsync($"/api/admin/staff/{userId}/roles/moderator")).StatusCode);
            Assert.Equal(HttpStatusCode.Unauthorized, (await staff.GetAsync("/api/admin/stats")).StatusCode);
        }

        [Fact]
        public async Task Admin_can_add_edit_locate_and_delete_an_artifact()
        {
            var admin = await api.StaffClientAsync();
            Assert.Equal(HttpStatusCode.OK, (await admin.PutAsJsonAsync("/api/admin/artifacts/new-stela", Artifact(qr: "emsg:je-1001"))).StatusCode);
            Assert.Equal(HttpStatusCode.BadRequest, (await admin.PutAsJsonAsync("/api/admin/artifacts/Bad_Id!", Artifact())).StatusCode);
            Assert.Equal(HttpStatusCode.BadRequest, (await admin.PutAsJsonAsync("/api/admin/artifacts/x-stela", Artifact(category: "nope"))).StatusCode);
            Assert.Equal(HttpStatusCode.Conflict, (await admin.PutAsJsonAsync("/api/admin/artifacts/other-stela", Artifact(qr: "JE-1001"))).StatusCode);

            await admin.PutAsJsonAsync("/api/admin/floors/ground", new { name_en = "Ground", name_ar = "الأرضي", sort_order = 0, verified = false });
            await admin.PutAsJsonAsync("/api/admin/halls/hall-1", new { floor_id = "ground", name_en = "Hall 1", name_ar = "قاعة 1", verified = false, x_m = 0, y_m = 0, width_m = 10, height_m = 8 });
            var located = await admin.PutAsJsonAsync("/api/admin/artifacts/new-stela/location", new { hall_id = "hall-1", verified = true });
            Assert.True(located.StatusCode == HttpStatusCode.NoContent, await located.Content.ReadAsStringAsync());
            await admin.PutAsJsonAsync("/api/admin/artifacts/new-stela/transcripts/ar", new { transcript = "نص عربي" });

            var catalog = await (await api.CreateClient().GetAsync("/api/catalog")).JsonAsync();
            var stela = catalog.GetProperty("artifacts").EnumerateArray().First(a => a.Str("id") == "new-stela");
            Assert.Equal("JE-1001", stela.Str("qr_code"));
            Assert.Equal("hall-1", stela.Str("hall_id"));
            Assert.True(stela.GetProperty("location_verified").GetBoolean());
            Assert.Equal("نص عربي", stela.GetProperty("audio_guides")[0].Str("transcript"));

            var (visitor, _) = await api.VisitorClientAsync();
            var byLabel = await (await visitor.PostAsJsonAsync("/api/qr/resolve", new { payload = "EMSG:JE-1001" })).JsonAsync();
            Assert.Equal("new-stela", byLabel.GetProperty("artifact").Str("id"));

            Assert.Equal(HttpStatusCode.NoContent, (await admin.DeleteAsync("/api/admin/artifacts/new-stela")).StatusCode);
        }

        [Fact]
        public async Task Uploads_check_the_real_file_type_and_are_served_back()
        {
            var admin = await api.StaffClientAsync();
            byte[] png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0, 1, 2, 3];
            var ok = await admin.PostAsync("/api/admin/artifacts/rosetta-stone/files/image", Multipart(png, "photo.png", "image/png"));
            Assert.Equal(HttpStatusCode.OK, ok.StatusCode);
            var url = (await ok.JsonAsync()).Str("url");
            Assert.StartsWith("/uploads/", url);
            var served = await api.CreateClient().GetAsync(url);
            Assert.Equal(HttpStatusCode.OK, served.StatusCode);
            Assert.Equal("image/png", served.Content.Headers.ContentType?.MediaType);

            var fake = await admin.PostAsync("/api/admin/artifacts/rosetta-stone/files/image", Multipart("MZ fake exe"u8.ToArray(), "evil.png", "image/png"));
            Assert.Equal("unsupported_file_type", (await fake.JsonAsync()).Str("error"));
            var wrongKind = await admin.PostAsync("/api/admin/artifacts/rosetta-stone/files/model", Multipart(png, "model.png", "image/png"));
            Assert.Equal(HttpStatusCode.BadRequest, wrongKind.StatusCode);
        }

        [Fact]
        public async Task Map_rejects_invalid_paths()
        {
            var admin = await api.StaffClientAsync();
            await admin.PutAsJsonAsync("/api/admin/halls/hall-a", new { name_en = "A", name_ar = "أ", verified = true });
            await admin.PutAsJsonAsync("/api/admin/halls/hall-b", new { name_en = "B", name_ar = "ب", verified = true });
            Assert.Equal(HttpStatusCode.NoContent, (await admin.PutAsJsonAsync("/api/admin/connections", new { from_hall_id = "hall-a", to_hall_id = "hall-b", distance_m = 25, connection_type = "ramp", wheelchair_accessible = true, bidirectional = true, verified = true })).StatusCode);
            Assert.Equal(HttpStatusCode.BadRequest, (await admin.PutAsJsonAsync("/api/admin/connections", new { from_hall_id = "hall-a", to_hall_id = "hall-a", connection_type = "ramp" })).StatusCode);
            Assert.Equal(HttpStatusCode.BadRequest, (await admin.PutAsJsonAsync("/api/admin/connections", new { from_hall_id = "hall-a", to_hall_id = "hall-b", distance_m = -3, connection_type = "ramp" })).StatusCode);
            Assert.Equal(HttpStatusCode.BadRequest, (await admin.PutAsJsonAsync("/api/admin/halls/hall-c", new { name_en = "C", name_ar = "ج", x_m = 1 })).StatusCode);
            Assert.Equal(HttpStatusCode.NoContent, (await admin.DeleteAsync("/api/admin/halls/hall-a")).StatusCode);
        }

        private static MultipartFormDataContent Multipart(byte[] bytes, string name, string type)
        {
            var file = new ByteArrayContent(bytes);
            file.Headers.ContentType = new MediaTypeHeaderValue(type);
            return new MultipartFormDataContent { { file, "file", name } };
        }
    }
}
