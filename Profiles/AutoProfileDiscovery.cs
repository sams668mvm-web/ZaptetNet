using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using NeVZapret.Engine;

namespace NeVZapret.Profiles;

public sealed record AutoProfileCandidate(string Name, string FilePath, string Arguments, int Score);

/// <summary>
/// Ищет подходящий BAT-профиль Zapret, извлекает из него команду winws
/// и проверяет, что аргументы можно подготовить без неизвестных переменных.
/// BAT-файлы не запускаются.
/// </summary>
public static class AutoProfileDiscovery
{
    private const int MaxDirectories = 700;
    private const int MaxDepth = 6;
    private const long MaxBatchFileSize = 512 * 1024;

    private static readonly string[] ExcludedNameParts =
    {
        "install", "uninstall", "service", "blockcheck", "check", "reset",
        "update", "ipset", "task", "kill", "stop", "remove", "delete"
    };

    public static AutoProfileCandidate? FindBest(string root, string executablePath, string bundleDirectory)
    {
        if (string.IsNullOrWhiteSpace(root) || !Directory.Exists(root))
            return null;

        var selectedRoot = Path.GetFullPath(root);
        var executableDirectory = Path.GetDirectoryName(Path.GetFullPath(executablePath));
        var effectiveRoot = Path.GetFileName(selectedRoot).Equals("bin", StringComparison.OrdinalIgnoreCase) &&
                            string.Equals(selectedRoot, executableDirectory, StringComparison.OrdinalIgnoreCase)
            ? Directory.GetParent(selectedRoot)?.FullName ?? selectedRoot
            : selectedRoot;

        var candidates = new List<AutoProfileCandidate>();
        var queue = new Queue<(string Path, int Depth)>();
        queue.Enqueue((effectiveRoot, 0));

        var visited = 0;
        while (queue.Count > 0 && visited < MaxDirectories)
        {
            var (directory, depth) = queue.Dequeue();
            visited++;

            try
            {
                foreach (var file in Directory.EnumerateFiles(directory, "*.bat", SearchOption.TopDirectoryOnly))
                {
                    try
                    {
                        var info = new FileInfo(file);
                        if (info.Length == 0 || info.Length > MaxBatchFileSize)
                            continue;

                        var name = Path.GetFileNameWithoutExtension(file);
                        if (ExcludedNameParts.Any(part => name.Contains(part, StringComparison.OrdinalIgnoreCase)))
                            continue;

                        var args = BatchProfileImporter.ExtractArguments(file);
                        var expanded = ArgumentExpander.Expand(args, executablePath, effectiveRoot, out var unresolved);

                        if (unresolved.Count > 0 || string.IsNullOrWhiteSpace(expanded))
                            continue;

                        // Для универсального профиля нужны правила захвата и фильтрации трафика.
                        if (!expanded.Contains("--wf-", StringComparison.OrdinalIgnoreCase) ||
                            !expanded.Contains("--filter-", StringComparison.OrdinalIgnoreCase))
                            continue;

                        candidates.Add(new AutoProfileCandidate(name, file, expanded, Score(name)));
                    }
                    catch
                    {
                        // Неподходящие и повреждённые BAT-файлы пропускаются.
                    }
                }

                if (depth >= MaxDepth)
                    continue;

                foreach (var child in Directory.EnumerateDirectories(directory))
                {
                    var childName = Path.GetFileName(child);
                    if (childName.StartsWith(".", StringComparison.Ordinal) ||
                        childName.Equals("$RECYCLE.BIN", StringComparison.OrdinalIgnoreCase) ||
                        childName.Equals("System Volume Information", StringComparison.OrdinalIgnoreCase))
                        continue;

                    queue.Enqueue((child, depth + 1));
                }
            }
            catch (UnauthorizedAccessException) { }
            catch (IOException) { }
        }

        return candidates
            .OrderByDescending(candidate => candidate.Score)
            .ThenBy(candidate => candidate.FilePath, StringComparer.OrdinalIgnoreCase)
            .FirstOrDefault();
    }

    private static int Score(string name)
    {
        var value = name.ToLowerInvariant();
        var score = 0;

        if (value.Contains("general")) score += 100;
        if (value.Contains("alt")) score += 25;
        if (value.Contains("recommended") || value.Contains("default")) score += 15;
        if (value.Contains("discord")) score += 5;
        if (value.Contains("youtube")) score += 2;

        return score;
    }
}
