using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using NeVZapret.Models;

namespace NeVZapret.Engine;

public static class EngineLocator
{
    private static readonly string[] PreferredFolders =
    {
        "zapret-winws", "zapret", "Zapret", "bin", "win"
    };

    private const int MaxDirectoriesVisited = 400;
    private const int MaxDepth = 4;

    public static EngineDetection Inspect(string? selectedPath)
    {
        if (string.IsNullOrWhiteSpace(selectedPath))
            return Empty("Папка Zapret не выбрана.");

        string full;
        try { full = Path.GetFullPath(selectedPath); }
        catch { return Empty("Путь к папке указан некорректно."); }
        if (!Directory.Exists(full)) return Empty("Указанная папка не существует.", full);

        var exe = FindExecutable(full);
        if (exe is null) return Empty("В выбранной папке не найден winws.exe. Сначала проверена папка zapret-winws.", full);

        var exeDir = Path.GetDirectoryName(exe)!;
        var searchDirs = new[] { exeDir, full, Path.Combine(full, "zapret-winws") }
            .Where(Directory.Exists).Distinct(StringComparer.OrdinalIgnoreCase).ToArray();

        bool Has(string file) => searchDirs.Any(d => File.Exists(Path.Combine(d, file)));
        var hasCygwin = Has("cygwin1.dll");
        var hasDll = Has("WinDivert.dll");
        var has64 = Has("WinDivert64.sys");
        var has32 = Has("WinDivert32.sys");
        var hasDriver = has64 || has32;

        var missing = new List<string>();
        if (!hasCygwin) missing.Add("cygwin1.dll");
        if (!hasDll) missing.Add("WinDivert.dll");
        if (!hasDriver) missing.Add("WinDivert64.sys / WinDivert32.sys");
        var message = missing.Count == 0
            ? "winws.exe и основные сопутствующие файлы обнаружены. Фактическая загрузка драйвера ещё не подтверждена."
            : "winws.exe найден. Не обнаружены: " + string.Join(", ", missing) + ".";

        return new(exe, full, hasCygwin, hasDll, hasDriver, message);
    }

    private static string? FindExecutable(string root)
    {
        foreach (var folder in PreferredFolders)
        {
            var candidate = Path.Combine(root, folder, "winws.exe");
            if (File.Exists(candidate)) return candidate;
        }
        var direct = Path.Combine(root, "winws.exe");
        if (File.Exists(direct)) return direct;

        // Резервный поиск в ширину: не больше MaxDirectoriesVisited папок и глубины MaxDepth.
        // Недоступная папка пропускается, а не обрывает весь поиск.
        var queue = new Queue<(string Path, int Depth)>();
        queue.Enqueue((root, 0));
        var visited = 0;
        while (queue.Count > 0 && visited < MaxDirectoriesVisited)
        {
            var (current, depth) = queue.Dequeue();
            visited++;
            try
            {
                if (depth > 0)
                {
                    var candidate = Path.Combine(current, "winws.exe");
                    if (File.Exists(candidate)) return candidate;
                }
                if (depth >= MaxDepth) continue;

                foreach (var directory in Directory.EnumerateDirectories(current))
                {
                    var name = Path.GetFileName(directory);
                    if (name.StartsWith('.') || name.StartsWith('$') ||
                        name.Equals("System Volume Information", StringComparison.OrdinalIgnoreCase)) continue;
                    queue.Enqueue((directory, depth + 1));
                }
            }
            catch (UnauthorizedAccessException) { }
            catch (IOException) { }
        }
        return null;
    }

    private static EngineDetection Empty(string message, string? path = null) =>
        new(null, path, false, false, false, message);
}
