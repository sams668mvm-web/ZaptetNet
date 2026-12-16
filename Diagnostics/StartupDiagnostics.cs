using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using NeVZapret.Engine;
using NeVZapret.Models;

namespace NeVZapret.Diagnostics;

public sealed record DiagnosticItem(string Name, bool Passed, string Details);

public static class StartupDiagnostics
{
    public static IReadOnlyList<DiagnosticItem> Run(EngineDetection? detection, string arguments)
    {
        var items = new List<DiagnosticItem>();
        var isAdmin = OperatingSystem.IsWindows() &&
            new System.Security.Principal.WindowsPrincipal(System.Security.Principal.WindowsIdentity.GetCurrent())
                .IsInRole(System.Security.Principal.WindowsBuiltInRole.Administrator);
        items.Add(new("Права администратора", isAdmin,
            isAdmin ? "Приложение запущено от администратора." : "Приложение запущено без прав администратора: WinDivert и остановка движка работать не будут."));
        items.Add(new("winws.exe", detection?.ExecutablePath is { } exe && File.Exists(exe),
            detection?.ExecutablePath ?? "Исполняемый файл не найден."));
        items.Add(new("cygwin1.dll", detection?.HasCygwinDll == true,
            detection?.HasCygwinDll == true ? "Файл найден." : "Файл не найден рядом с движком или в ожидаемых каталогах."));
        items.Add(new("WinDivert.dll", detection?.HasWinDivertDll == true,
            detection?.HasWinDivertDll == true ? "Файл найден." : "Файл не найден."));
        items.Add(new("WinDivert driver files", detection?.HasWinDivertDriver == true,
            detection?.HasWinDivertDriver == true ? "Найден хотя бы один файл драйвера." : "Файлы драйвера не найдены."));
        items.Add(new("Аргументы запуска", !string.IsNullOrWhiteSpace(arguments),
            string.IsNullOrWhiteSpace(arguments) ? "Аргументы не заданы." : "Аргументы заданы; их корректность проверится только при запуске."));
        var (state, details) = WinDivertProbe.CheckDevice();
        items.Add(new("Устройство WinDivert", state == WinDivertDeviceState.Available, details));
        return items;
    }
}
