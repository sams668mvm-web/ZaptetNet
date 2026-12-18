$ErrorActionPreference = "Stop"
$root = Get-Location
$mainFile = Join-Path $root "MainWindow.xaml.cs"
$projectFile = Join-Path $root "NeVZapret.csproj"
foreach ($f in @($mainFile,$projectFile)) { if (-not (Test-Path $f)) { throw "Не найден файл: $f" } }

# --- 1. Новые файлы -------------------------------------------------------
$tcp = @'
using System;
using System.Diagnostics;

namespace NeVZapret.Engine;

/// <summary>
/// Профили Zapret 2 используют поддельные пакеты с отрицательной меткой времени TCP (tcp_ts=-600000).
/// Сервер отбрасывает их только если на ПК включены TCP timestamps; иначе соединение ломается
/// (YouTube: ERR_SSL_PROTOCOL_ERROR). service.bat включает их той же командой.
/// </summary>
public static class TcpTimestamps
{
    public static void EnsureEnabled(Action<string> log)
    {
        try
        {
            var psi = new ProcessStartInfo("netsh", "interface tcp set global timestamps=enabled")
            {
                UseShellExecute = false, CreateNoWindow = true,
                RedirectStandardOutput = true, RedirectStandardError = true
            };
            using var p = Process.Start(psi);
            if (p is null) { log("TCP timestamps: не удалось запустить netsh."); return; }
            if (!p.WaitForExit(5000)) { try { p.Kill(); } catch { } log("TCP timestamps: netsh не ответил за 5 с."); return; }
            var text = (p.StandardOutput.ReadToEnd() + p.StandardError.ReadToEnd()).Trim();
            log(p.ExitCode == 0 ? "TCP timestamps включены (требуется профилям Zapret 2)." : "TCP timestamps: netsh вернул код " + p.ExitCode + ". " + text);
        }
        catch (Exception ex) { log("TCP timestamps: " + ex.Message); }
    }
}
'@
Set-Content (Join-Path $root "Engine/TcpTimestamps.cs") $tcp -Encoding UTF8

$tg = @'
using System;
using System.IO;
using System.Linq;

namespace NeVZapret.Profiles;

/// <summary>
/// Добавляет Telegram в списки пака Zapret 2 (в паке Discord/YouTube Telegram не покрыт).
/// Дописывает только отсутствующие строки, помечая блок маркером. Ничего не запускает.
/// </summary>
public static class TelegramLists
{
    private const string Marker = "# NeVZapret: Telegram";
    private static readonly string[] Domains =
    {
        "telegram.org", "t.me", "telegram.me", "telegra.ph", "web.telegram.org", "core.telegram.org",
        "api.telegram.org", "telesco.pe", "cdn-telegram.org", "tdesktop.com"
    };
    private static readonly string[] Ranges =
    {
        "91.108.4.0/22", "91.108.8.0/22", "91.108.12.0/22", "91.108.16.0/22", "91.108.20.0/22",
        "91.108.56.0/22", "109.239.140.0/24", "149.154.160.0/20", "185.76.151.0/24", "95.161.64.0/20"
    };

    public static string Ensure(string? bundleDirectory)
    {
        try
        {
            if (string.IsNullOrWhiteSpace(bundleDirectory)) return "Списки Telegram: папка пака не определена.";
            var lists = Path.Combine(bundleDirectory, "lists");
            if (!Directory.Exists(lists)) return "Списки Telegram: папка lists не найдена, пропуск.";
            var a = Append(Path.Combine(lists, "list-general-user.txt"), Domains, "# Never leave this file empty\r\ndomain.example.abc\r\n");
            var b = Append(Path.Combine(lists, "ipset-all.txt"), Ranges, "203.0.113.113/32\r\n");
            return $"Списки Telegram: домены {(a ? "добавлены" : "уже есть")}, диапазоны {(b ? "добавлены" : "уже есть")}.";
        }
        catch (Exception ex) { return "Списки Telegram: " + ex.Message; }
    }

    private static bool Append(string file, string[] lines, string defaultContent)
    {
        var text = File.Exists(file) ? File.ReadAllText(file) : defaultContent;
        if (text.Contains(Marker, StringComparison.Ordinal)) return false;
        if (!text.EndsWith('\n')) text += "\r\n";
        text += Marker + "\r\n" + string.Join("\r\n", lines) + "\r\n";
        File.WriteAllText(file, text);
        return true;
    }
}
'@
Set-Content (Join-Path $root "Profiles/TelegramLists.cs") $tg -Encoding UTF8

# --- 2. MainWindow.xaml.cs ------------------------------------------------
$main = Get-Content -Raw -Encoding UTF8 $mainFile

# 2a. Встроенная папка engine рядом с exe, если сохранённой папки нет.
if (-not $main.Contains("// v1.6.0 bundled engine")) {
    $anchor = 'FolderPathBox.Text = string.IsNullOrWhiteSpace(store.LastBundlePath) ? "Папка не выбрана" : store.LastBundlePath;'
    if (-not $main.Contains($anchor)) { throw "Не найден блок LoadProfiles (папка Zapret)." }
    $ins = $anchor + @'

        // v1.6.0 bundled engine: если сохранённой папки нет, берём engine рядом с приложением.
        {
            var bundled = Path.Combine(AppContext.BaseDirectory, "engine");
            if (Directory.Exists(bundled) && (FolderPathBox.Text == "Папка не выбрана" || !Directory.Exists(FolderPathBox.Text)))
            {
                FolderPathBox.Text = bundled;
                _profiles.Store.LastBundlePath = bundled;
            }
        }
'@
    $main = $main.Replace($anchor, $ins)
}

# 2b. Перед запуском: TCP timestamps и списки Telegram.
if (-not $main.Contains("TcpTimestamps.EnsureEnabled")) {
    $anchor = 'await _engine.StartAsync(_lastExecutable, _lastWorkingDirectory, _lastArguments);'
    if (-not $main.Contains($anchor)) { throw "Не найден вызов StartAsync." }
    $pre = "AddLog(TelegramLists.Ensure(_detection.BundleDirectory));`r`n            TcpTimestamps.EnsureEnabled(AddLog);`r`n            "
    $main = $main.Replace($anchor, $pre + $anchor)
}
if (-not $main.Contains("using NeVZapret.Profiles;")) { $main = "using NeVZapret.Profiles;`r`n" + $main }
Set-Content $mainFile $main -Encoding UTF8

# --- 3. Версия --------------------------------------------------------------
$project = Get-Content -Raw -Encoding UTF8 $projectFile
$project = [regex]::Replace($project,'<Version>[^<]+</Version>','<Version>1.6.0</Version>')
$project = [regex]::Replace($project,'<FileVersion>[^<]+</FileVersion>','<FileVersion>1.6.0.0</FileVersion>')
Set-Content $projectFile $project -Encoding UTF8
Write-Host "NeVZapret v1.6.0 patch applied."
