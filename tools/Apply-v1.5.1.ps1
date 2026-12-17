$ErrorActionPreference = "Stop"
$mainFile = Join-Path (Get-Location) "MainWindow.xaml.cs"
$xamlFile = Join-Path (Get-Location) "MainWindow.xaml"
$projectFile = Join-Path (Get-Location) "NeVZapret.csproj"
$appFile = Join-Path (Get-Location) "App.xaml.cs"
foreach ($f in @($mainFile,$xamlFile,$projectFile,$appFile)) { if (-not (Test-Path $f)) { throw "Не найден файл: $f" } }

$main = Get-Content -Raw -Encoding UTF8 $mainFile
$main = $main.Replace('NeVZapret v1.4 готов. Поддержка профилей BAT и Zapret 2.x включена.','NeVZapret v1.5.1 готов. Расширенный поиск BAT-профилей включён.')

# Hook the scan into folder inspection (selected root, not bin directory).
$marker = 'AddLog("Проверка устройства WinDivert: " + details);'
if (-not $main.Contains("UpdateBatProfileStatus(autoFill: true)")) {
    if (-not $main.Contains($marker)) { throw "Не найден блок InspectFolder." }
    $main = $main.Replace($marker, $marker + "`r`n        UpdateBatProfileStatus(autoFill: true);")
}

# Remove older handlers by brace matching (only these methods, nothing between them).
function Remove-Method([string]$text, [string]$name) {
    $m = [regex]::Match($text, '(?m)^[ \t]*(private|public|internal)[^\r\n;=]*\b' + [regex]::Escape($name) + '\s*\([^)]*\)\s*\r?\n?\s*\{')
    if (-not $m.Success) { return $text }
    $depth = 0; $i = $m.Index + $m.Length - 1
    for (; $i -lt $text.Length; $i++) {
        if ($text[$i] -eq '{') { $depth++ }
        elseif ($text[$i] -eq '}') { $depth--; if ($depth -eq 0) { break } }
    }
    if ($depth -ne 0) { throw "Не удалось найти конец метода $name." }
    $end = $i + 1
    while ($end -lt $text.Length -and ($text[$end] -eq "`r" -or $text[$end] -eq "`n")) { $end++ }
    return $text.Remove($m.Index, $end - $m.Index)
}
$main = Remove-Method $main 'AutoFindProfileButton_Click'
$main = Remove-Method $main 'UpdateBatProfileStatus'
$methods=@'
    private void AutoFindProfileButton_Click(object sender, RoutedEventArgs e)
    {
        UpdateBatProfileStatus(autoFill: true, showMessage: true, force: true);
    }

    private void UpdateBatProfileStatus(bool autoFill, bool showMessage = false, bool force = false)
    {
        var selectedRoot = FolderPathBox.Text;
        if (string.IsNullOrWhiteSpace(selectedRoot) || selectedRoot == "Папка не выбрана" ||
            !Directory.Exists(selectedRoot) || string.IsNullOrWhiteSpace(_detection?.ExecutablePath))
        {
            BatProfileCheck.Text = "Не выполнено: выберите корневую папку Zapret";
            return;
        }

        var result = AutoProfileDiscovery.Search(selectedRoot, _detection!.ExecutablePath!, selectedRoot);
        BatProfileCheck.Text = $"Найдено BAT: {result.BatchFilesFound}; распознано профилей: {result.ProfilesParsed}";
        AddLog("Поиск BAT-профилей: " + result.Details);

        if (!autoFill || (!force && !string.IsNullOrWhiteSpace(ArgumentsBox.Text))) return;
        if (result.Best is null)
        {
            if (showMessage)
                MessageBox.Show(result.Details + "\n\nПроверьте, что BAT-файл содержит команду winws.exe или winws2.exe.",
                    "Автопоиск BAT-профиля", MessageBoxButton.OK, MessageBoxImage.Information);
            return;
        }

        ArgumentsBox.Text = result.Best.Arguments;
        AddLog($"Автоматически загружен профиль «{Path.GetFileName(result.Best.FilePath)}». BAT-файл не запускался.");
        if (showMessage)
            MessageBox.Show($"Найден профиль: {Path.GetFileName(result.Best.FilePath)}\n\nПараметры запуска заполнены. Проверьте их перед запуском.",
                "Профиль найден", MessageBoxButton.OK, MessageBoxImage.Information);
    }

'@
$profileMarker='    private void ProfileCombo_SelectionChanged'
if (-not $main.Contains($profileMarker)) { throw "Не найден обработчик выбора профиля." }
$main=$main.Replace($profileMarker,$methods+$profileMarker)
Set-Content $mainFile $main -Encoding UTF8

$xaml=Get-Content -Raw -Encoding UTF8 $xamlFile
if (-not $xaml.Contains('x:Name="BatProfileCheck"')) {
    $driver='<TextBlock x:Name="DriverCheck" Text="Не проверен" FontSize="15" Margin="0,3,0,10"/>'
    if (-not $xaml.Contains($driver)) { throw "Не найден элемент DriverCheck в XAML." }
    $diag=$driver + "`r`n      <TextBlock Text=""Поиск BAT-профилей"" Foreground=""{StaticResource Muted}""/>`r`n      <TextBlock x:Name=""BatProfileCheck"" Text=""Не проверено"" FontSize=""13"" TextWrapping=""Wrap"" Margin=""0,3,0,10""/>"
    $xaml=$xaml.Replace($driver,$diag)
}
if (-not $xaml.Contains('Content="Автопоиск .bat"')) {
    $pattern='<Button\s+Content="Импортировать \.bat"\s+Click="ImportBatchButton_Click"\s*/>'
    $replacement='<Button Content="Автопоиск .bat" Click="AutoFindProfileButton_Click"/>'+"`r`n       "+'$0'
    $updated=[regex]::Replace($xaml,$pattern,$replacement,1)
    if ($updated -eq $xaml) { throw "Не найдена кнопка импорта BAT." }
    $xaml=$updated
}
$xaml=$xaml.Replace('v1.4 • ZAPRET 2.x','v1.5.1 • ZAPRET 2.x')
Set-Content $xamlFile $xaml -Encoding UTF8

$project=Get-Content -Raw -Encoding UTF8 $projectFile
$project=[regex]::Replace($project,'<Version>[^<]+</Version>','<Version>1.5.1</Version>')
$project=[regex]::Replace($project,'<FileVersion>[^<]+</FileVersion>','<FileVersion>1.5.1.0</FileVersion>')
Set-Content $projectFile $project -Encoding UTF8
$app=Get-Content -Raw -Encoding UTF8 $appFile
$app=$app.Replace('NeVZapret_SingleInstance_v14','NeVZapret_SingleInstance_v151').Replace('NeVZapret_SingleInstance_v15','NeVZapret_SingleInstance_v151')
Set-Content $appFile $app -Encoding UTF8
Write-Host "NeVZapret v1.5.1 patch applied."
