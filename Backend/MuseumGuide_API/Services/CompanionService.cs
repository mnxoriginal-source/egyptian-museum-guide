using System.Text.Json;
using System.Text.RegularExpressions;
using Anthropic;
using Anthropic.Exceptions;
using Anthropic.Models.Beta;
using Anthropic.Models.Beta.Messages;
using MuseumGuide_API.Data;
using MuseumGuide_API.DTOs;
using MuseumGuide_API.Infrastructure;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace MuseumGuide_API.Services
{
    public record ChatTurn(bool FromUser, string Content);

    /// <summary>The language model behind the companion. Swappable in tests.</summary>
    public interface ICompanionModel
    {
        bool IsConfigured { get; }
        /// <summary>Returns the answer text, or null when the model declined.</summary>
        Task<string?> AskAsync(string system, IReadOnlyList<ChatTurn> turns, CancellationToken ct);
    }

    /// <summary>Claude via the official Anthropic SDK. The API key stays on the server.</summary>
    public class ClaudeCompanionModel(IOptions<AiOptions> options) : ICompanionModel
    {
        public bool IsConfigured => !string.IsNullOrWhiteSpace(options.Value.AnthropicApiKey);

        public async Task<string?> AskAsync(string system, IReadOnlyList<ChatTurn> turns, CancellationToken ct)
        {
            var client = new AnthropicClient { ApiKey = options.Value.AnthropicApiKey };
            var parameters = new MessageCreateParams
            {
                Model = options.Value.Model,
                MaxTokens = 16000,
                // Short museum Q&A: low effort keeps answers quick without changing the model.
                OutputConfig = new BetaOutputConfig { Effort = Effort.Low },
                // If the model declines for a safety reason, the API retries on a fallback model.
                Betas = [AnthropicBeta.ServerSideFallback2026_07_01],
                Fallbacks = new Default(),
                System = system,
                Messages = [.. turns.Select(t => t.FromUser
                    ? (BetaMessageParam)new BetaUserMessageParam { Content = t.Content }
                    : new BetaAssistantMessageParam { Content = t.Content })],
            };
            try
            {
                var response = await client.Beta.Messages.Create(parameters, ct);
                if (response.StopReason == BetaStopReason.Refusal) return null;
                var text = string.Join("\n", response.Content.Select(b => b.Value).OfType<BetaTextBlock>().Select(b => b.Text)).Trim();
                return text.Length == 0 ? null : text;
            }
            catch (AnthropicRateLimitException)
            {
                throw new ApiException(429, "rate_limited");
            }
            catch (AnthropicUnauthorizedException)
            {
                throw ApiException.Unavailable("ai_not_configured");
            }
            catch (AnthropicApiException)
            {
                throw new ApiException(502, "ai_unavailable");
            }
        }
    }

    public interface ICompanionService
    {
        Task<CompanionResponse> AskAsync(CompanionRequest request, CancellationToken ct);
    }

    /// <summary>
    /// Answers questions using only this guide's catalog rows as the factual source, and tells the
    /// model to say so when the catalog has no verified answer.
    /// </summary>
    public partial class CompanionService(AppDbContext db, ICompanionModel model) : ICompanionService
    {
        [GeneratedRegex(@"\[([a-z0-9-]{2,80})\]")] private static partial Regex IdMarker();

        public async Task<CompanionResponse> AskAsync(CompanionRequest r, CancellationToken ct)
        {
            if (!model.IsConfigured) throw ApiException.Unavailable("ai_not_configured");
            var question = r.Message.Trim();
            if (question.Length == 0) throw ApiException.BadRequest("empty_message");
            var ar = r.Locale != "en";

            var artifacts = await db.Artifacts.AsNoTracking().OrderBy(a => a.SortOrder).Take(80).ToListAsync(ct);
            var knowledge = artifacts.Select(a => new
            {
                id = a.Id,
                name = ar ? a.NameAr : a.NameEn,
                category = a.CategoryId,
                period = ar ? a.PeriodAr : a.PeriodEn,
                summary = ar ? a.SummaryAr : a.SummaryEn,
                description = ar ? a.DescriptionAr : a.DescriptionEn,
                discovery = ar ? a.DiscoveryAr : a.DiscoveryEn,
                location = ar ? a.LocationAr : a.LocationEn,
                verification = a.VerificationStatus.ToString().ToLowerInvariant(),
                source = a.SourceUrl,
            }).ToList();

            var system = string.Join("\n", new[]
            {
                ar ? "أنت مرشد متحفي ودود للمتحف المصري. أجب بالعربية الفصحى المبسطة." : "You are a friendly museum guide for the Egyptian Museum. Answer in clear English.",
                "Use ONLY the CATALOG below as your factual source about objects, locations and provenance.",
                "If the catalog does not contain the answer, say plainly that the guide has no verified information on it. Never invent dates, discovery details, gallery locations or provenance.",
                "Entries with verification 'illustrative' or 'unverified' must be described as such.",
                "You may suggest related catalog objects or a visiting order, but never claim walking distances or hall positions unless the catalog states them.",
                "When you mention an object, include its id in square brackets, e.g. [rosetta-stone], so the app can link it.",
                "Keep answers under 180 words.",
                "CATALOG (JSON): " + JsonSerializer.Serialize(knowledge),
                r.ArtifactId is { } focus && QrPayload.IsValidId(focus) ? "The visitor is currently viewing: " + focus : "",
            }.Where(s => s.Length > 0));

            var turns = (r.History ?? [])
                .Where(t => t.Role is "user" or "assistant" && !string.IsNullOrWhiteSpace(t.Content))
                .TakeLast(10)
                .Select(t => new ChatTurn(t.Role == "user", t.Content.Length > 1200 ? t.Content[..1200] : t.Content))
                .Append(new ChatTurn(true, question))
                .ToList();
            // The conversation must start with the visitor.
            while (turns.Count > 0 && !turns[0].FromUser) turns.RemoveAt(0);

            var answer = await model.AskAsync(system, turns, ct) ?? throw new ApiException(502, "ai_unavailable");
            var known = knowledge.Select(k => k.id).ToHashSet();
            var referenced = IdMarker().Matches(answer).Select(m => m.Groups[1].Value).Where(known.Contains).Distinct().ToList();
            return new CompanionResponse(answer, referenced, knowledge.Count);
        }
    }
}
