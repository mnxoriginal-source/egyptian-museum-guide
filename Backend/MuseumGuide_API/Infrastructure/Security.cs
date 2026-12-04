using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;

namespace MuseumGuide_API.Infrastructure
{
    /// <summary>Visit-code and session-token primitives. Plaintext codes and tokens are never stored.</summary>
    public static class AccessCodes
    {
        /// <summary>Unambiguous alphabet: no 0/O, 1/I/L, so codes survive being read aloud or handwritten.</summary>
        public const string Alphabet = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
        public const int Length = 10;

        public static string Sha256Hex(string value) =>
            Convert.ToHexStringLower(SHA256.HashData(Encoding.UTF8.GetBytes(value)));

        /// <summary>Uppercase, strip spaces/dashes. Null if it cannot be a code.</summary>
        public static string? Normalize(string? raw)
        {
            if (string.IsNullOrWhiteSpace(raw)) return null;
            var cleaned = new string(raw.ToUpperInvariant().Where(c => c != ' ' && c != '-').ToArray());
            if (cleaned.Length != Length || cleaned.Any(c => !Alphabet.Contains(c))) return null;
            return cleaned;
        }

        /// <summary>Cryptographically random, without modulo bias.</summary>
        public static string Generate()
        {
            var chars = new char[Length];
            for (var i = 0; i < Length; i++) chars[i] = Alphabet[RandomNumberGenerator.GetInt32(Alphabet.Length)];
            return new string(chars);
        }

        /// <summary>Display form for staff: ABCDE-FGHJK.</summary>
        public static string Format(string code) => $"{code[..5]}-{code[5..]}";

        /// <summary>256-bit URL-safe random token handed to the visitor once.</summary>
        public static string NewSessionToken() =>
            Convert.ToBase64String(RandomNumberGenerator.GetBytes(32)).TrimEnd('=').Replace('+', '-').Replace('/', '_');

        public static string ClientFingerprint(string? ip, string salt) =>
            Sha256Hex($"{salt}:{ip ?? "unknown"}")[..32];
    }

    public abstract record QrTarget;
    public sealed record ArtifactQr(string Id) : QrTarget;
    public sealed record HallQr(string Id) : QrTarget;
    public sealed record LabelQr(string Code) : QrTarget;

    /// <summary>
    /// Parses scanned QR payloads. Accepted forms (same rules as the mobile app):
    ///   emsg://artifact/&lt;id&gt;, emsg://hall/&lt;id&gt;, https://host/artifacts/&lt;id&gt;, EMSG:&lt;label-code&gt;.
    /// Anything else is rejected.
    /// </summary>
    public static partial class QrPayload
    {
        [GeneratedRegex("^[a-z0-9][a-z0-9-]{1,79}$")] private static partial Regex IdPattern();
        [GeneratedRegex("^emsg://(artifact|hall)/([^/?#\\s]+)/?$", RegexOptions.IgnoreCase)] private static partial Regex SchemePattern();
        [GeneratedRegex("^EMSG:([A-Z0-9-]{3,40})$", RegexOptions.IgnoreCase)] private static partial Regex LabelPattern();
        [GeneratedRegex("^/artifacts/([^/]+)/?$")] private static partial Regex WebPathPattern();

        public static bool IsValidId(string? id) => id is not null && IdPattern().IsMatch(id);

        public static QrTarget? Parse(string? raw)
        {
            if (raw is null) return null;
            var value = raw.Trim();
            if (value.Length == 0 || value.Length > 512) return null;

            var scheme = SchemePattern().Match(value);
            if (scheme.Success)
            {
                var id = Decode(scheme.Groups[2].Value)?.ToLowerInvariant();
                if (!IsValidId(id)) return null;
                return scheme.Groups[1].Value.Equals("hall", StringComparison.OrdinalIgnoreCase) ? new HallQr(id!) : new ArtifactQr(id!);
            }
            var label = LabelPattern().Match(value);
            if (label.Success) return new LabelQr(label.Groups[1].Value.ToUpperInvariant());

            if (!Uri.TryCreate(value, UriKind.Absolute, out var uri) || uri.Scheme != Uri.UriSchemeHttps) return null;
            var path = WebPathPattern().Match(uri.AbsolutePath);
            if (!path.Success) return null;
            var webId = Decode(path.Groups[1].Value)?.ToLowerInvariant();
            return IsValidId(webId) ? new ArtifactQr(webId!) : null;
        }

        private static string? Decode(string value)
        {
            try
            {
                var decoded = Uri.UnescapeDataString(value);
                // Invalid escapes are left as-is by UnescapeDataString; treat them as invalid input.
                return decoded.Contains('%') ? null : decoded;
            }
            catch (UriFormatException) { return null; }
        }
    }

    public static class Paymob
    {
        /// <summary>Fields of the transaction callback "obj", concatenated in this order (Paymob HMAC docs).</summary>
        public static readonly string[] HmacFields =
        [
            "amount_cents", "created_at", "currency", "error_occured", "has_parent_transaction", "id",
            "integration_id", "is_3d_secure", "is_auth", "is_capture", "is_refunded", "is_standalone_payment",
            "is_voided", "order.id", "owner", "pending", "source_data.pan", "source_data.sub_type",
            "source_data.type", "success",
        ];

        public static string HmacMessage(System.Text.Json.JsonElement obj)
        {
            var sb = new StringBuilder();
            foreach (var path in HmacFields)
            {
                var node = obj;
                var found = true;
                foreach (var key in path.Split('.'))
                {
                    if (node.ValueKind != System.Text.Json.JsonValueKind.Object || !node.TryGetProperty(key, out node)) { found = false; break; }
                }
                if (!found || node.ValueKind == System.Text.Json.JsonValueKind.Null) continue;
                sb.Append(node.ValueKind switch
                {
                    System.Text.Json.JsonValueKind.True => "true",
                    System.Text.Json.JsonValueKind.False => "false",
                    System.Text.Json.JsonValueKind.String => node.GetString(),
                    _ => node.GetRawText(),
                });
            }
            return sb.ToString();
        }

        public static string HmacSha512Hex(string secret, string message) =>
            Convert.ToHexStringLower(HMACSHA512.HashData(Encoding.UTF8.GetBytes(secret), Encoding.UTF8.GetBytes(message)));

        public static bool SignatureMatches(string secret, string message, string? signature)
        {
            if (string.IsNullOrEmpty(signature)) return false;
            var expected = Encoding.ASCII.GetBytes(HmacSha512Hex(secret, message));
            var actual = Encoding.ASCII.GetBytes(signature.ToLowerInvariant());
            return CryptographicOperations.FixedTimeEquals(expected, actual);
        }
    }
}
