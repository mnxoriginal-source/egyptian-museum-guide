using MuseumGuide_API.Infrastructure;
using Microsoft.Extensions.Options;

namespace MuseumGuide_API.Services
{
    public enum UploadKind { Image, Audio, Model }

    public interface IFileStorage
    {
        string RootPath { get; }
        /// <summary>Saves the upload under a random name and returns its public path ("/uploads/...").</summary>
        Task<string> SaveAsync(IFormFile file, UploadKind kind, CancellationToken ct);
        void TryDelete(string? publicPath);
    }

    public class LocalFileStorage : IFileStorage
    {
        public const string PublicPrefix = "/uploads/";

        private static readonly Dictionary<UploadKind, string[]> AllowedExtensions = new()
        {
            [UploadKind.Image] = [".jpg", ".jpeg", ".png", ".webp"],
            [UploadKind.Audio] = [".mp3", ".m4a", ".aac", ".ogg"],
            [UploadKind.Model] = [".glb"],
        };

        private readonly UploadOptions _options;

        public LocalFileStorage(IOptions<UploadOptions> options, IWebHostEnvironment env)
        {
            _options = options.Value;
            RootPath = Path.IsPathRooted(_options.Directory) ? _options.Directory : Path.Combine(env.ContentRootPath, _options.Directory);
            Directory.CreateDirectory(RootPath);
        }

        public string RootPath { get; }

        public async Task<string> SaveAsync(IFormFile file, UploadKind kind, CancellationToken ct)
        {
            if (file.Length == 0) throw ApiException.BadRequest("empty_file");
            var limit = kind switch { UploadKind.Image => _options.MaxImageBytes, UploadKind.Audio => _options.MaxAudioBytes, _ => _options.MaxModelBytes };
            if (file.Length > limit) throw new ApiException(413, "file_too_large");
            var ext = Path.GetExtension(file.FileName).ToLowerInvariant();
            if (!AllowedExtensions[kind].Contains(ext)) throw ApiException.BadRequest("unsupported_file_type");

            await using var stream = file.OpenReadStream();
            var header = new byte[12];
            var read = await stream.ReadAtLeastAsync(header, header.Length, throwOnEndOfStream: false, ct);
            if (!LooksLike(kind, ext, header[..read])) throw ApiException.BadRequest("unsupported_file_type");
            stream.Position = 0;

            var name = $"{Guid.NewGuid():N}{ext}";
            var target = Path.Combine(RootPath, name);
            await using (var output = File.Create(target))
            {
                await stream.CopyToAsync(output, ct);
            }
            return PublicPrefix + name;
        }

        public void TryDelete(string? publicPath)
        {
            if (publicPath is null || !publicPath.StartsWith(PublicPrefix, StringComparison.Ordinal)) return;
            var name = Path.GetFileName(publicPath[PublicPrefix.Length..]);
            var full = Path.Combine(RootPath, name);
            try { if (File.Exists(full)) File.Delete(full); } catch (IOException) { }
        }

        /// <summary>Checks magic bytes so a renamed executable cannot be served as an image.</summary>
        internal static bool LooksLike(UploadKind kind, string ext, byte[] h)
        {
            bool Starts(params byte[] sig) => h.Length >= sig.Length && h.AsSpan(0, sig.Length).SequenceEqual(sig);
            return kind switch
            {
                UploadKind.Image => ext switch
                {
                    ".png" => Starts(0x89, 0x50, 0x4E, 0x47),
                    ".webp" => Starts(0x52, 0x49, 0x46, 0x46) && h.Length >= 12 && h.AsSpan(8, 4).SequenceEqual("WEBP"u8),
                    _ => Starts(0xFF, 0xD8, 0xFF),
                },
                UploadKind.Model => Starts(0x67, 0x6C, 0x54, 0x46), // "glTF"
                UploadKind.Audio => ext switch
                {
                    ".mp3" => Starts(0x49, 0x44, 0x33) || (h.Length >= 2 && h[0] == 0xFF && (h[1] & 0xE0) == 0xE0),
                    ".ogg" => Starts(0x4F, 0x67, 0x67, 0x53),
                    ".aac" => h.Length >= 2 && h[0] == 0xFF && (h[1] & 0xF0) == 0xF0,
                    _ => h.Length >= 8 && h.AsSpan(4, 4).SequenceEqual("ftyp"u8), // .m4a
                },
                _ => false,
            };
        }
    }
}
