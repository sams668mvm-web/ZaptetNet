using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using System.Threading;
using System.Windows;

namespace NeVZapret;

public partial class App : Application
{
    private Mutex? _instanceMutex;
    private bool _ownsMutex;

    protected override void OnStartup(StartupEventArgs e)
    {
        // Окно может быть не показано (запуск в трее), поэтому завершение — только явное.
        ShutdownMode = ShutdownMode.OnExplicitShutdown;

        const string mutexName = @"Local\NeVZapret_SingleInstance_v12";
        _instanceMutex = new Mutex(initiallyOwned: true, mutexName, out bool createdNew);
        _ownsMutex = createdNew;
        if (!createdNew)
        {
            MessageBox.Show("NeVZapret уже запущен. Проверьте значок приложения в системном трее.",
                "NeVZapret", MessageBoxButton.OK, MessageBoxImage.Information);
            Shutdown();
            return;
        }

        base.OnStartup(e);
        SessionEnding += (_, _) => (MainWindow as MainWindow)?.PrepareForSessionEnd();

        var window = new MainWindow();
        MainWindow = window;
        // --minimized (автозапуск): только значок в трее, окно не показывается.
        if (!e.Args.Contains("--minimized", StringComparer.OrdinalIgnoreCase))
            window.Show();
    }

    protected override void OnExit(ExitEventArgs e)
    {
        if (_ownsMutex)
        {
            try { _instanceMutex?.ReleaseMutex(); } catch (ApplicationException) { }
        }
        _instanceMutex?.Dispose();
        base.OnExit(e);
    }
}
