$ErrorActionPreference = "Stop"

$root = (Get-Location).Path
$mainFile = Join-Path $root "MainWindow.xaml.cs"
$xamlFile = Join-Path $root "MainWindow.xaml"
$projectFile = Join-Path $root "NeVZapret.csproj"
$appFile = Join-Path $root "App.xaml.cs"

foreach ($file in @($mainFile, $xamlFile, $projectFile, $appFile)) {
    if (-not (Test-Path $file)) {
        throw "Не найден файл проекта: $file. Запустите скрипт из корня NeVZapret."
    }
}

# Не применяем изменения повторно.
$main = Get-Content -Raw -Encoding UTF8 $mainFile
if ($main.Contains("TryAutoImportProfile")) {
    Write-Host "Патч NeVZapret 1.5 уже применён."
    exit 0
}

$oldLog = 'AddLog("NeVZapret v1.4 готов. Поддержка профилей BAT и Zapret 2.x включена.");'
$newLog = 'AddLog("NeVZapret v1.5 готов. Автопоиск BAT-профиля и поддержка Zapret 2.x включены.");'
if (-not $main.Contains($oldLog)) { throw "Не найден ожидаемый фрагмент версии в MainWindow.xaml.cs." }
$main = $main.Replace($oldLog, $newLog)

$inspectAnchor = 'AddLog("Проверка устройства WinDivert: " + details);'
$inspectInsert = @'
AddLog("Проверка устройства WinDivert: " + details);
        if (string.IsNullOrWhiteSpace(ArgumentsBox.Text))
            TryAutoImportProfile(showMessage: false);
'@
if (-not $main.Contains($inspectAnchor)) { throw "Не найден блок InspectFolder в MainWindow.xaml.cs." }
$main = $main.Replace($inspectAnchor, $inspectInsert.TrimEnd())

$methodAnchor = '    private void ProfileCombo_SelectionChanged(object sender, SelectionChangedEventArgs e)'
$methods = @'
    private void AutoFindProfileButton_Click(object sender, RoutedEventArgs e)
    {
        TryAutoImportProfile(showMessage: true, force: true);
    }

    private void TryAutoImportProfile(bool showMessage, bool force = false)
    {
        if (!force && !string.IsNullOrWhiteSpace(ArgumentsBox.Text))
            return;

        var executablePath = _detection?.ExecutablePath;
        var bundleDirectory = _detection?.BundleDirectory;
        if (string.IsNullOrWhiteSpace(executablePath) || string.IsNullOrWhiteSpace(bundleDirectory))
        {
            if (showMessage)
                MessageBox.Show("Сначала выберите папку Zapret и убедитесь, что в ней найден winws.exe или winws2.exe.",
                    "Автопоиск профиля", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }

        var candidate = AutoProfileDiscovery.FindBest(
            bundleDirectory,
            executablePath,
            bundleDirectory);

        if (candidate is null)
        {
            AddLog("Автопоиск BAT-профиля: подходящий профиль не найден.");
            if (showMessage)
                MessageBox.Show("Подходящий BAT-профиль не найден. Убедитесь, что в выбранной папке Zapret есть общий профиль, например general.bat или general (ALT).bat.",
                    "Автопоиск профиля", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }

        ArgumentsBox.Text = candidate.Arguments;
        AddLog($"Автоматически найден профиль «{Path.GetFileName(candidate.FilePath)}». Параметры извлечены; BAT-файл не запускался.");

        if (showMessage)
            MessageBox.Show($"Найден профиль: {Path.GetFileName(candidate.FilePath)}\n\nПараметры запуска заполнены. Перед запуском проверьте их в поле «Параметры запуска». Сам BAT-файл приложение не запускало.",
                "Профиль найден", MessageBoxButton.OK, MessageBoxImage.Information);
    }

'@
if (-not $main.Contains($methodAnchor)) { throw "Не найдено место для добавления обработчика автопоиска." }
$main = $main.Replace($methodAnchor, $methods + $methodAnchor)
Set-Content -Path $mainFile -Value $main -Encoding UTF8

$xaml = Get-Content -Raw -Encoding UTF8 $xamlFile
$oldButton = '<Button Content="Импортировать .bat" Click="ImportBatchButton_Click"/><Button Content="Сохранить профиль" Click="SaveProfileButton_Click"/>'
$newButton = '<Button Content="Автопоиск .bat" Click="AutoFindProfileButton_Click"/><Button Content="Импортировать .bat" Click="ImportBatchButton_Click"/><Button Content="Сохранить профиль" Click="SaveProfileButton_Click"/>'
if (-not $xaml.Contains($oldButton)) { throw "Не найден ряд кнопок профиля в MainWindow.xaml." }
$xaml = $xaml.Replace($oldButton, $newButton)
$xaml = $xaml.Replace('Text="Вставьте аргументы из проверенного профиля Zapret"', 'Text="Аргументы будут найдены автоматически или импортированы из BAT-профиля"')
$xaml = $xaml.Replace('v1.4 • ZAPRET 2.x', 'v1.5 • ZAPRET 2.x')
Set-Content -Path $xamlFile -Value $xaml -Encoding UTF8

$project = Get-Content -Raw -Encoding UTF8 $projectFile
$project = $project.Replace('<Version>1.4.0</Version>', '<Version>1.5.0</Version>')
$project = $project.Replace('<FileVersion>1.4.0.0</FileVersion>', '<FileVersion>1.5.0.0</FileVersion>')
Set-Content -Path $projectFile -Value $project -Encoding UTF8

$app = Get-Content -Raw -Encoding UTF8 $appFile
$app = $app.Replace('NeVZapret_SingleInstance_v14', 'NeVZapret_SingleInstance_v15')
Set-Content -Path $appFile -Value $app -Encoding UTF8

Write-Host "Патч NeVZapret 1.5 успешно применён."
