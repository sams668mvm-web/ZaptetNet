$ErrorActionPreference = "Stop"
$root = Get-Location
$discoveryFile = Join-Path $root "Profiles/AutoProfileDiscovery.cs"
$projectFile = Join-Path $root "NeVZapret.csproj"
foreach ($f in @($discoveryFile,$projectFile)) {
    if (-not (Test-Path $f)) { throw "Не найден файл: $f" }
}

# v1.5.7 удалял создание user-lists, хотя service.bat Zapret 2.0.0 создаёт их
# перед запуском. Возвращаем безопасное создание только отсутствующих файлов.
$src = Get-Content -Raw -Encoding UTF8 $discoveryFile
if (-not $src.Contains("EnsureUserLists(Path.GetDirectoryName(Path.GetFullPath(best.FilePath))!);")) {
    $needle = "        var limit = timedOut ?"
    if (-not $src.Contains($needle)) { throw "Не найдено место для восстановления user-lists." }
    $src = $src.Replace($needle, "        if (best is not null) EnsureUserLists(Path.GetDirectoryName(Path.GetFullPath(best.FilePath))!);`r`n" + $needle)
}
if (-not $src.Contains("private static void EnsureUserLists(")) {
    $marker = "    private static readonly Regex WinwsExeRegex"
    $method = @'
    /// <summary>Повторяет load_user_lists из service.bat: создаёт только отсутствующие файлы-заглушки.</summary>
    private static void EnsureUserLists(string directory)
    {
        try
        {
            var lists = Path.Combine(directory, "lists");
            if (!Directory.Exists(lists)) return;
            void Make(string name, string content)
            {
                var path = Path.Combine(lists, name);
                if (!File.Exists(path)) File.WriteAllText(path, content);
            }
            Make("ipset-exclude-user.txt", "203.0.113.113/32\r\n");
            Make("list-general-user.txt", "# Never leave this file empty\r\ndomain.example.abc\r\n");
            Make("list-exclude-user.txt", "domain.example.abc\r\n");
        }
        catch { }
    }

'@
    if (-not $src.Contains($marker)) { throw "Не найден маркер для добавления EnsureUserLists." }
    $src = $src.Replace($marker, $method + $marker)
}

# Добавляем чтение game_filter.enabled по логике service.bat.
$needle = '        var mode = "ws-disorder";'
$game = @'
        // Game Filter: service.bat использует 12 как заглушку, если фильтр выключен.
        var gameTcp = "12";
        var gameUdp = "12";
        try
        {
            foreach (var dir in new[] { Path.GetDirectoryName(Path.GetFullPath(file))!, root })
            {
                var gameFile = Path.Combine(dir, "utils", "game_filter.enabled");
                if (!File.Exists(gameFile)) continue;
                var config = File.ReadAllText(gameFile);
                var gm = Regex.Match(config, @"^\s*mode\s*=\s*(all|tcp|udp|disabled)\s*$",
                    RegexOptions.IgnoreCase | RegexOptions.Multiline);
                var gameMode = gm.Success ? gm.Groups[1].Value.ToLowerInvariant() : "disabled";
                var tcpMatch = Regex.Match(config, @"^\s*tcp\s*=\s*([0-9,\- ]+)\s*$",
                    RegexOptions.IgnoreCase | RegexOptions.Multiline);
                var udpMatch = Regex.Match(config, @"^\s*udp\s*=\s*([0-9,\- ]+)\s*$",
                    RegexOptions.IgnoreCase | RegexOptions.Multiline);
                var tcp = tcpMatch.Success ? tcpMatch.Groups[1].Value.Trim() : "1024-65535";
                var udp = udpMatch.Success ? udpMatch.Groups[1].Value.Trim() : "1024-65535";
                bool ValidPorts(string value) => value.Split(',', StringSplitOptions.RemoveEmptyEntries)
                    .All(part =>
                    {
                        var p = part.Trim().Split('-', StringSplitOptions.TrimEntries);
                        return p.Length == 1
                            ? int.TryParse(p[0], out var n) && n >= 1 && n <= 65535
                            : p.Length == 2 && int.TryParse(p[0], out var a) && int.TryParse(p[1], out var b)
                              && a >= 1 && b <= 65535 && a <= b;
                    });
                if (!ValidPorts(tcp)) tcp = "1024-65535";
                if (!ValidPorts(udp)) udp = "1024-65535";
                if (gameMode == "all") { gameTcp = tcp; gameUdp = udp; }
                else if (gameMode == "tcp") gameTcp = tcp;
                else if (gameMode == "udp") gameUdp = udp;
                break;
            }
        }
        catch { gameTcp = "12"; gameUdp = "12"; }
        vars["GameFilter"] = gameTcp == "12" && gameUdp == "12" ? "12" : gameTcp;
        vars["GameFilterTCP"] = gameTcp;
        vars["GameFilterUDP"] = gameUdp;

'@
if (-not $src.Contains($needle)) { throw "Не найдено место чтения youtube_ws." }
if (-not $src.Contains("var gameTcp =")) { $src = $src.Replace($needle, $game + $needle) }

Set-Content $discoveryFile $src -Encoding UTF8

$project = Get-Content -Raw -Encoding UTF8 $projectFile
$project = [regex]::Replace($project, '<Version>[^<]+</Version>', '<Version>1.5.8</Version>')
$project = [regex]::Replace($project, '<FileVersion>[^<]+</FileVersion>', '<FileVersion>1.5.8.0</FileVersion>')
Set-Content $projectFile $project -Encoding UTF8

Write-Host "NeVZapret v1.5.8 patch applied."
