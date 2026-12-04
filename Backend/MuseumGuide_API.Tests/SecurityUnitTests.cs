using System.Text.Json;
using MuseumGuide_API.Infrastructure;
using MuseumGuide_API.Services;

namespace MuseumGuide_API.Tests
{
    public class SecurityUnitTests
    {
        [Fact]
        public void Generated_codes_use_the_unambiguous_alphabet_and_are_unique()
        {
            var codes = Enumerable.Range(0, 2000).Select(_ => AccessCodes.Generate()).ToList();
            Assert.All(codes, c => Assert.True(c.Length == 10 && c.All(AccessCodes.Alphabet.Contains)));
            Assert.Equal(codes.Count, codes.Distinct().Count());
        }

        [Fact]
        public void Normalize_accepts_display_form_and_rejects_junk()
        {
            var code = AccessCodes.Generate();
            Assert.Equal(code, AccessCodes.Normalize(AccessCodes.Format(code).ToLowerInvariant()));
            Assert.Null(AccessCodes.Normalize("ABCDE-FGHI0"));
            Assert.Null(AccessCodes.Normalize("SHORT"));
            Assert.Null(AccessCodes.Normalize(null));
        }

        [Fact]
        public void Sha256_matches_known_vector() =>
            Assert.Equal("ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", AccessCodes.Sha256Hex("abc"));

        [Fact]
        public void Session_tokens_are_long_url_safe_and_unique()
        {
            var a = AccessCodes.NewSessionToken();
            Assert.True(a.Length >= 43);
            Assert.Matches("^[A-Za-z0-9_-]+$", a);
            Assert.NotEqual(a, AccessCodes.NewSessionToken());
        }

        [Theory]
        [InlineData("emsg://artifact/rosetta-stone", "artifact:rosetta-stone")]
        [InlineData("EMSG://HALL/hall-10/", "hall:hall-10")]
        [InlineData("https://guide.example/artifacts/narmer-palette", "artifact:narmer-palette")]
        [InlineData(" EMSG:je-1234 ", "label:JE-1234")]
        public void Qr_parser_accepts_supported_forms(string raw, string expected)
        {
            var t = QrPayload.Parse(raw);
            var actual = t switch { ArtifactQr a => "artifact:" + a.Id, HallQr h => "hall:" + h.Id, LabelQr l => "label:" + l.Code, _ => "none" };
            Assert.Equal(expected, actual);
        }

        [Theory]
        [InlineData("")]
        [InlineData("hello")]
        [InlineData("http://guide.example/artifacts/abc")]
        [InlineData("javascript:alert(1)")]
        [InlineData("emsg://artifact/../etc")]
        [InlineData("emsg://artifact/%E0%A4%A")]
        [InlineData("https://x.example/artifacts/a/b")]
        public void Qr_parser_rejects_hostile_content(string raw) => Assert.Null(QrPayload.Parse(raw));

        [Fact]
        public void Qr_parser_rejects_oversized_payloads() => Assert.Null(QrPayload.Parse(new string('x', 600)));

        [Fact]
        public void Paymob_hmac_message_is_field_ordered_and_signature_verifies()
        {
            var obj = JsonDocument.Parse("""
                {"amount_cents":10000,"created_at":"t","currency":"EGP","error_occured":false,"has_parent_transaction":false,"id":7,
                 "integration_id":1,"is_3d_secure":true,"is_auth":false,"is_capture":false,"is_refunded":false,"is_standalone_payment":true,
                 "is_voided":false,"order":{"id":9},"owner":3,"pending":false,"source_data":{"pan":"2346","sub_type":"MasterCard","type":"card"},"success":true}
                """).RootElement;
            var message = Paymob.HmacMessage(obj);
            Assert.Equal("10000tEGPfalsefalse71truefalsefalsefalsetruefalse93false2346MasterCardcardtrue", message);
            var sig = Paymob.HmacSha512Hex("secret", message);
            Assert.True(Paymob.SignatureMatches("secret", message, sig.ToUpperInvariant()));
            Assert.False(Paymob.SignatureMatches("other", message, sig));
            Assert.False(Paymob.SignatureMatches("secret", message, null));
        }

        [Theory]
        [InlineData(UploadKind.Image, ".png", new byte[] { 0x89, 0x50, 0x4E, 0x47, 0, 0, 0, 0 }, true)]
        [InlineData(UploadKind.Image, ".jpg", new byte[] { 0xFF, 0xD8, 0xFF, 0xE0 }, true)]
        [InlineData(UploadKind.Image, ".jpg", new byte[] { 0x4D, 0x5A, 0x90, 0x00 }, false)]
        [InlineData(UploadKind.Model, ".glb", new byte[] { 0x67, 0x6C, 0x54, 0x46, 2, 0, 0, 0 }, true)]
        [InlineData(UploadKind.Audio, ".mp3", new byte[] { 0x49, 0x44, 0x33, 4 }, true)]
        [InlineData(UploadKind.Audio, ".m4a", new byte[] { 0, 0, 0, 0x20, 0x66, 0x74, 0x79, 0x70 }, true)]
        public void Upload_signature_check(UploadKind kind, string ext, byte[] header, bool expected) =>
            Assert.Equal(expected, LocalFileStorage.LooksLike(kind, ext, header));
    }
}
