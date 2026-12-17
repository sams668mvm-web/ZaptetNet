$ErrorActionPreference = "Stop"
$root = (Get-Location).Path
$mainFile = Join-Path $root "MainWindow.xaml.cs"
$xamlFile = Join-Path $root "MainWindow.xaml"
$projectFile = Join-Path $root "NeVZapret.csproj"
$appFile = Join-Path $root "App.xaml.cs"
$profileFile = Join-Path $root "Profiles/AutoProfileDiscovery.cs"

foreach ($file in @($mainFile,$xamlFile,$projectFile,$appFile,$profileFile)) {
    if (-not (Test-Path $file)) { throw "Не найден файл проекта: $file" }
}

$main = Get-Content -Raw -Encoding UTF8 $mainFile
$main = $main.Replace('AddLog("NeVZapret v1.4 готов. Поддержка профилей BAT и Zapret 2.x включена.");',
                      'AddLog("NeVZapret v1.5 готов. Автопоиск BAT-профиля и поддержка Zapret 2.x включены.");')

$anchor = 'AddLog("Проверка устройства WinDivert: " + details);'
$insert = @'
AddLog("Проверка устройства WinDivert: " + details);
        if (string.IsNullOrWhiteSpace(ArgumentsBox.Text))
            TryAutoImportProfile(showMessage: false);
'@
if (-not $main.Contains("TryAutoImportProfile(showMessage: false)") -and $main.Contains($anchor)) {
    $main = $main.Replace($anchor,$insert.TrimEnd())
}

if (-not $main.Contains("private void AutoFindProfileButton_Click")) {
    $methodAnchor = '    private void ProfileCombo_SelectionChanged(object sender, SelectionChangedEventArgs e)'
    if (-not $main.Contains($methodAnchor)) { throw "Не найдено место для обработчика автопоиска." }
    $methods = @'
    private void AutoFindProfileButton_Click(object sender, RoutedEventArgs e)
    {
        TryAutoImportProfile(showMessage: true, force: true);
    }

    private void TryAutoImportProfile(bool showMessage, bool force = false)
    {
        if (!force && !string.IsNullOrWhiteSpace(ArgumentsBox.Text)) return;

        var executablePath = _detection?.ExecutablePath;
        var bundleDirectory = _detection?.BundleDirectory;
        if (string.IsNullOrWhiteSpace(executablePath) || string.IsNullOrWhiteSpace(bundleDirectory))
        {
            if (showMessage)
                MessageBox.Show("Сначала выберите папку Zapret и проверьте наличие winws.exe или winws2.exe.",
                    "Автопоиск профиля", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }

        var candidate = AutoProfileDiscovery.FindBest(bundleDirectory, executablePath, bundleDirectory);
        if (candidate is null)
        {
            AddLog("Автопоиск BAT-профиля: подходящий профиль не найден.");
            if (showMessage)
                MessageBox.Show("Подходящий BAT-профиль не найден. Проверьте наличие общего BAT-профиля в папке Zapret.",
                    "Автопоиск профиля", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }

        ArgumentsBox.Text = candidate.Arguments;
        AddLog($"Автоматически найден профиль «{Path.GetFileName(candidate.FilePath)}». BAT-файл не запускался.");
        if (showMessage)
            MessageBox.Show($"Найден профиль: {Path.GetFileName(candidate.FilePath)}\n\nПараметры заполнены. Проверьте их перед запуском. BAT-файл не исполнялся.",
                "Профиль найден", MessageBoxButton.OK, MessageBoxImage.Information);
    }

'@
    $main = $main.Replace($methodAnchor,$methods+$methodAnchor)
}
Set-Content -Path $mainFile -Value $main -Encoding UTF8

$xaml = Get-Content -Raw -Encoding UTF8 $xamlFile
if (-not $xaml.Contains('Content="Автопоиск .bat"')) {
    $pattern = '<Button\s+Content="Импортировать \.bat"\s+Click="ImportBatchButton_Click"\s*/>'
    $replacement = '<Button Content="Автопоиск .bat" Click="AutoFindProfileButton_Click"/>' + "`r`n       " + '$0'
    $updated = [regex]::Replace($xaml,$pattern,$replacement,1)
    if ($updated -eq $xaml) { throw "Не найдена кнопка импорта BAT в MainWindow.xaml." }
    $xaml = $updated
}
$xaml = $xaml.Replace('Text="Вставьте аргументы из проверенного профиля Zapret"',
                      'Text="Аргументы будут найдены автоматически или импортированы из BAT-профиля"')
$xaml = $xaml.Replace('v1.4 • ZAPRET 2.x','v1.5 • ZAPRET 2.x')
Set-Content -Path $xamlFile -Value $xaml -Encoding UTF8

$project = Get-Content -Raw -Encoding UTF8 $projectFile
$project = $project.Replace('<Version>1.4.0</Version>','<Version>1.5.0</Version>')
$project = $project.Replace('<FileVersion>1.4.0.0</FileVersion>','<FileVersion>1.5.0.0</FileVersion>')
Set-Content -Path $projectFile -Value $project -Encoding UTF8

$app = Get-Content -Raw -Encoding UTF8 $appFile
$app = $app.Replace('NeVZapret_SingleInstance_v14','NeVZapret_SingleInstance_v15')
Set-Content -Path $appFile -Value $app -Encoding UTF8
Write-Host "NeVZapret v1.5 patch applied successfully."
