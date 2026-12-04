using Microsoft.AspNetCore.Diagnostics;

namespace MuseumGuide_API.Infrastructure
{
    /// <summary>
    /// Expected failure with a stable machine-readable code. Returned as {"error": code}
    /// so the mobile app can show a translated message (see AppFailure.fromServer in the app).
    /// </summary>
    public class ApiException(int status, string code, string? detail = null) : Exception(detail ?? code)
    {
        public int Status { get; } = status;
        public string Code { get; } = code;

        public static ApiException BadRequest(string code = "invalid_parameters") => new(400, code);
        public static ApiException NotFound(string code = "not_found") => new(404, code);
        public static ApiException Forbidden(string code = "forbidden") => new(403, code);
        public static ApiException Conflict(string code) => new(409, code);
        public static ApiException Unavailable(string code) => new(503, code);
    }

    public sealed class GlobalExceptionHandler(ILogger<GlobalExceptionHandler> logger) : IExceptionHandler
    {
        public async ValueTask<bool> TryHandleAsync(HttpContext http, Exception exception, CancellationToken ct)
        {
            if (exception is ApiException api)
            {
                http.Response.StatusCode = api.Status;
                await http.Response.WriteAsJsonAsync(new Dictionary<string, string> { ["error"] = api.Code }, ct);
                return true;
            }
            if (exception is BadHttpRequestException)
            {
                http.Response.StatusCode = 400;
                await http.Response.WriteAsJsonAsync(new Dictionary<string, string> { ["error"] = "invalid_body" }, ct);
                return true;
            }
            logger.LogError(exception, "Unhandled error on {Path}", http.Request.Path);
            http.Response.StatusCode = 500;
            await http.Response.WriteAsJsonAsync(new Dictionary<string, string> { ["error"] = "internal_error" }, ct);
            return true;
        }
    }

    public static class RateLimits
    {
        public const string Redeem = "redeem";
        public const string Login = "login";
        public const string Companion = "companion";
    }
}
