using System.Net;
using System.Net.Http.Json;
using MuseumGuide_API.Infrastructure;
using MuseumGuide_API.Models;

namespace MuseumGuide_API.Tests
{
    [Collection(ApiCollection.Name)]
    public class AccessTests(ApiFactory api)
    {
        [Fact]
        public async Task Code_redeems_once_and_the_session_validates()
        {
            var staff = await api.StaffClientAsync();
            var code = (await api.GenerateCodesAsync(staff))[0];
            Assert.Matches("^[A-Z2-9]{5}-[A-Z2-9]{5}$", code);

            var visitor = api.CreateClient();
            var res = await visitor.PostAsJsonAsync("/api/access/redeem", new { code = code.ToLowerInvariant() });
            Assert.Equal(HttpStatusCode.OK, res.StatusCode);
            var body = await res.JsonAsync();
            Assert.Equal("authorized", body.Str("status"));
            var token = body.Str("session_token");
            Assert.True(token.Length >= 43);

            visitor.DefaultRequestHeaders.Add("X-Museum-Session", token);
            var check = await visitor.GetAsync("/api/access/session");
            Assert.Equal(HttpStatusCode.OK, check.StatusCode);
            Assert.Equal("active", (await check.JsonAsync()).Str("status"));

            var again = await api.CreateClient().PostAsJsonAsync("/api/access/redeem", new { code });
            Assert.Equal(HttpStatusCode.Conflict, again.StatusCode);
            Assert.Equal("used", (await again.JsonAsync()).Str("status"));
        }

        [Fact]
        public async Task Plaintext_codes_and_tokens_are_never_stored()
        {
            var staff = await api.StaffClientAsync();
            var code = (await api.GenerateCodesAsync(staff))[0];
            var normalized = AccessCodes.Normalize(code)!;
            using var db = api.Db();
            var row = db.AccessCodes.Single(c => c.CodeHash == AccessCodes.Sha256Hex(normalized));
            Assert.Equal(64, row.CodeHash.Length);
            Assert.DoesNotContain(db.AccessCodes, c => c.CodeHash == normalized || c.Label == normalized);
        }

        [Fact]
        public async Task Concurrent_redemptions_of_one_code_open_exactly_one_visit()
        {
            var staff = await api.StaffClientAsync();
            var code = (await api.GenerateCodesAsync(staff))[0];
            var attempts = await Task.WhenAll(Enumerable.Range(0, 8).Select(_ =>
                api.CreateClient().PostAsJsonAsync("/api/access/redeem", new { code })));
            Assert.Equal(1, attempts.Count(r => r.StatusCode == HttpStatusCode.OK));
            Assert.Equal(7, attempts.Count(r => r.StatusCode == HttpStatusCode.Conflict));
        }

        [Theory]
        [InlineData("nope")]
        [InlineData("ABCDE-FGHI0")] // 0 and I are not in the alphabet
        [InlineData("'; DROP TABLE AccessCodes;--")]
        [InlineData("ZZZZZ-ZZZZZ")] // well-formed but never issued
        public async Task Bad_codes_are_invalid(string code)
        {
            var res = await api.CreateClient().PostAsJsonAsync("/api/access/redeem", new { code });
            Assert.Equal(HttpStatusCode.BadRequest, res.StatusCode);
            Assert.Equal("invalid", (await res.JsonAsync()).Str("status"));
        }

        [Fact]
        public async Task Expired_code_is_refused()
        {
            const string plain = "EXPRD23456";
            using (var db = api.Db())
            {
                db.AccessCodes.Add(new AccessCode
                {
                    Id = Guid.NewGuid(), CodeHash = AccessCodes.Sha256Hex(plain), ExpiresAt = DateTimeOffset.UtcNow.AddMinutes(-1),
                    SessionMinutes = 60, CreatedAt = DateTimeOffset.UtcNow.AddDays(-1),
                });
                await db.SaveChangesAsync();
            }
            var res = await api.CreateClient().PostAsJsonAsync("/api/access/redeem", new { code = "EXPRD-23456" });
            Assert.Equal("expired", (await res.JsonAsync()).Str("status"));
        }

        [Fact]
        public async Task Revoking_a_code_ends_its_visit_immediately()
        {
            var staff = await api.StaffClientAsync();
            var code = (await api.GenerateCodesAsync(staff))[0];
            var visitor = api.CreateClient();
            var redeemed = await (await visitor.PostAsJsonAsync("/api/access/redeem", new { code })).JsonAsync();
            visitor.DefaultRequestHeaders.Add("X-Museum-Session", redeemed.Str("session_token"));
            Assert.Equal(HttpStatusCode.OK, (await visitor.GetAsync("/api/me/favorites")).StatusCode);

            var list = await (await staff.GetAsync("/api/admin/codes")).JsonAsync();
            var sessionId = redeemed.Str("session_id");
            var id = list.GetProperty("codes").EnumerateArray()
                .First(c => c.GetProperty("sessions").EnumerateArray().Any(s => s.Str("id") == sessionId)).Str("id");
            Assert.Equal(HttpStatusCode.OK, (await staff.PostAsync($"/api/admin/codes/{id}/revoke", null)).StatusCode);

            var after = await visitor.GetAsync("/api/me/favorites");
            Assert.Equal(HttpStatusCode.Unauthorized, after.StatusCode);
            Assert.Equal("session_revoked", (await after.JsonAsync()).Str("error"));
            var check = await visitor.GetAsync("/api/access/session");
            Assert.Equal("revoked", (await check.JsonAsync()).Str("status"));
        }

        [Fact]
        public async Task Ending_a_visit_invalidates_the_token()
        {
            var (visitor, _) = await api.VisitorClientAsync();
            await visitor.PostAsync("/api/access/end", null);
            var res = await visitor.GetAsync("/api/me/progress");
            Assert.Equal("session_revoked", (await res.JsonAsync()).Str("error"));
        }

        [Fact]
        public async Task Visitor_endpoints_need_a_session()
        {
            var anonymous = api.CreateClient();
            var missing = await anonymous.GetAsync("/api/me/favorites");
            Assert.Equal(HttpStatusCode.Unauthorized, missing.StatusCode);
            Assert.Equal("session_missing", (await missing.JsonAsync()).Str("error"));

            anonymous.DefaultRequestHeaders.Add("X-Museum-Session", new string('x', 43));
            var invalid = await anonymous.PostAsJsonAsync("/api/qr/resolve", new { payload = "emsg://artifact/rosetta-stone" });
            Assert.Equal("session_invalid", (await invalid.JsonAsync()).Str("error"));
        }

        [Fact]
        public async Task Access_events_are_logged_without_ip_addresses()
        {
            await api.CreateClient().PostAsJsonAsync("/api/access/redeem", new { code = "WRONG-CODE2" });
            var staff = await api.StaffClientAsync();
            var events = await (await staff.GetAsync("/api/admin/activity")).JsonAsync();
            var invalid = events.GetProperty("events").EnumerateArray().First(e => e.Str("event") == "redeem_invalid");
            Assert.Equal(32, invalid.Str("client_fingerprint").Length);
            Assert.DoesNotContain("127.0.0.1", events.ToString());
        }
    }

    public class RedeemRateLimitFactory : ApiFactory
    {
        protected override int RedeemLimit => 3;
    }

    public class RateLimitTests(RedeemRateLimitFactory api) : IClassFixture<RedeemRateLimitFactory>
    {
        [Fact]
        public async Task Code_guessing_is_rate_limited()
        {
            var client = api.CreateClient();
            for (var i = 0; i < 3; i++) await client.PostAsJsonAsync("/api/access/redeem", new { code = "ABCDE-FGHJK" });
            var blocked = await client.PostAsJsonAsync("/api/access/redeem", new { code = "ABCDE-FGHJK" });
            Assert.Equal(HttpStatusCode.TooManyRequests, blocked.StatusCode);
            Assert.Equal("rate_limited", (await blocked.JsonAsync()).Str("status"));
        }
    }
}
