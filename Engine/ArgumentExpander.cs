using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using System.Text.RegularExpressions;

namespace NeVZapret.Engine;

/// <summary>
/// Приводит аргументы, вставленные из .bat-файла zapret, к виду, который понимает winws.exe и winws2.exe
/// при прямом запуске (без cmd.exe): подставляет %BIN%, %LISTS%, %~dp0, %GameFilter%,
/// переменные окружения, склеивает строки с «^» и отбрасывает префикс «start ... winws*.exe».
/// </summary>
public static class ArgumentExpander
{
    public static string Expand(string raw, string exePath, string? bundleDirectory, out IReadOnlyList<string> unresolved)
    {
        unresolved = Array.Empty<string>();
        if (string.IsNullOrWhiteSpace(raw)) return "";

        var exeDir = Path.GetDirectoryName(exePath)!;
        var exeName = Path.GetFileName(exePath);
        var root = string.IsNullOrWhiteSpace(bundleDirectory) ? exeDir : bundleDirectory!;
        var sep = Path.DirectorySeparatorChar.ToString();

        var s = raw.Replace("\r\n", "\n");
        s = Regex.Replace(s, @"\^[ \t]*\n", " ");            // продолжение строки в .bat
        s = s.Replace('\n', ' ').Replace('\t', ' ');

        // Вставлена вся команда: start "zapret" /min "%BIN%winws2.exe" или "%BIN%winws.exe" --wf-tcp=...
        var exeMatch = Regex.Match(s, @"(?:winws2|winws)\.exe", RegexOptions.IgnoreCase);
        var firstOption = s.IndexOf("--", StringComparison.Ordinal);
        if (exeMatch.Success && (firstOption < 0 || exeMatch.Index < firstOption))
            s = s[(exeMatch.Index + exeMatch.Length)..].TrimStart('"', ' ');

        var bin = exeDir.TrimEnd('\\', '/') + sep;
        var lists = FindLists(exeDir, root).TrimEnd('\\', '/') + sep;
        var rootWithSep = root.TrimEnd('\\', '/') + sep;

        s = Replace(s, "%BIN%", bin);
        s = Replace(s, "%LISTS%", lists);
        s = Replace(s, "%~dp0", rootWithSep);
        // В Flowseal-bundle отключённый «игровой фильтр» — это порт 12 (заглушка).
        s = Replace(s, "%GameFilter%", "12");
        s = Replace(s, "%GameFilterTCP%", "12");
        s = Replace(s, "%GameFilterUDP%", "12");
        s = Environment.ExpandEnvironmentVariables(s);

        var left = Regex.Matches(s, @"%[A-Za-z_][A-Za-z0-9_]*%").Select(m => m.Value).Distinct().ToList();
        unresolved = left;
        return Regex.Replace(s, @"\s{2,}", " ").Trim();
    }

    private static string Replace(string input, string token, string value) =>
        Regex.Replace(input, Regex.Escape(token), _ => value, RegexOptions.IgnoreCase);

    private static string FindLists(string exeDir, string root)
    {
        var candidates = new[]
        {
            Path.Combine(root, "lists"),
            Path.Combine(exeDir, "lists"),
            Path.GetFullPath(Path.Combine(exeDir, "..", "lists"))
        };
        return candidates.FirstOrDefault(Directory.Exists) ?? candidates[0];
    }
}
