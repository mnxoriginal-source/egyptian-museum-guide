namespace MuseumGuide_API.Infrastructure
{
    public class JwtOptions
    {
        public const string Section = "Jwt";
        public string Issuer { get; set; } = "MuseumGuide";
        public string Audience { get; set; } = "MuseumGuide.Staff";
        /// <summary>At least 32 characters. Set with user-secrets (run\setup-once.ps1 does this).</summary>
        public string SigningKey { get; set; } = "";
        public int AccessTokenHours { get; set; } = 12;
    }

    public class AppOptions
    {
        public const string Section = "App";
        public bool UseHttpsRedirection { get; set; } = true;
        /// <summary>Salt for hashing client IPs in the access log.</summary>
        public string FingerprintSalt { get; set; } = "";
        /// <summary>Public base URL of this API, used to build absolute links (e.g. payment return).</summary>
        public string PublicBaseUrl { get; set; } = "";
    }

    public class UploadOptions
    {
        public const string Section = "Uploads";
        public string Directory { get; set; } = "App_Data/uploads";
        public long MaxImageBytes { get; set; } = 10 * 1024 * 1024;
        public long MaxAudioBytes { get; set; } = 50 * 1024 * 1024;
        public long MaxModelBytes { get; set; } = 50 * 1024 * 1024;
    }

    /// <summary>Creates the first admin account on startup when no admin exists yet.</summary>
    public class BootstrapOptions
    {
        public const string Section = "Bootstrap";
        public string AdminEmail { get; set; } = "";
        public string AdminPassword { get; set; } = "";
        public string AdminName { get; set; } = "Museum Admin";
    }

    public class AiOptions
    {
        public const string Section = "AI";
        /// <summary>Anthropic API key. Empty = the companion reports "not configured".</summary>
        public string AnthropicApiKey { get; set; } = "";
        public string Model { get; set; } = "claude-opus-5-5";
        public int RequestsPerTenMinutes { get; set; } = 20;
    }

    public class PaymobOptions
    {
        public const string Section = "Paymob";
        public string SecretKey { get; set; } = "";
        public string PublicKey { get; set; } = "";
        public int IntegrationId { get; set; }
        public string HmacSecret { get; set; } = "";
        public string IntentionUrl { get; set; } = "https://accept.paymob.com/v1/intention/";
        public string CheckoutUrl { get; set; } = "https://accept.paymob.com/unifiedcheckout/";

        public bool IsConfigured =>
            !string.IsNullOrWhiteSpace(SecretKey) && !string.IsNullOrWhiteSpace(PublicKey) &&
            IntegrationId > 0 && !string.IsNullOrWhiteSpace(HmacSecret);
    }

    public class AccessOptions
    {
        public const string Section = "Access";
        public int RedeemAttemptsPerTenMinutes { get; set; } = 10;
    }
}
