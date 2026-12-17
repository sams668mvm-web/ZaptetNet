$ErrorActionPreference = "Stop"
# v1.5.4: adaptive window. Wraps the whole window content in a ScrollViewer so that
# nothing (folder buttons, command box) falls outside the visible area in a small window.
$xamlFile = Join-Path (Get-Location) "MainWindow.xaml"
$codeFile = Join-Path (Get-Location) "MainWindow.xaml.cs"
$projectFile = Join-Path (Get-Location) "NeVZapret.csproj"
foreach ($f in @($xamlFile,$codeFile,$projectFile)) { if (-not (Test-Path $f)) { throw "Не найден файл: $f" } }

$raw = Get-Content -Raw -Encoding UTF8 $xamlFile
if (-not $raw.Contains('x:Name="RootScroll"')) {
    $doc = New-Object System.Xml.XmlDocument
    $doc.PreserveWhitespace = $true
    $doc.LoadXml($raw)
    $win = $doc.DocumentElement
    $ns = $win.NamespaceURI
    $xns = "http://schemas.microsoft.com/winfx/2006/xaml"

    $content = @($win.ChildNodes | Where-Object { $_.NodeType -eq 'Element' -and -not $_.LocalName.StartsWith('Window.') })
    if ($content.Count -ne 1) { throw "Ожидался один корневой элемент внутри Window, найдено: $($content.Count)." }
    $child = $content[0]

    $scroll = $doc.CreateElement("ScrollViewer", $ns)
    $a = $doc.CreateAttribute("x", "Name", $xns); $a.Value = "RootScroll"; [void]$scroll.Attributes.Append($a)
    $scroll.SetAttribute("VerticalScrollBarVisibility", "Auto")
    $scroll.SetAttribute("HorizontalScrollBarVisibility", "Auto")

    $grid = $doc.CreateElement("Grid", $ns)
    $grid.SetAttribute("MinHeight", "{Binding ViewportHeight, ElementName=RootScroll}")
    $grid.SetAttribute("MinWidth", "{Binding ViewportWidth, ElementName=RootScroll}")

    [void]$win.ReplaceChild($scroll, $child)
    [void]$scroll.AppendChild($grid)
    [void]$grid.AppendChild($child)

    # Window attributes: resizable, small minimum size, no SizeToContent.
    if ($win.GetAttribute("ResizeMode") -in @("CanMinimize","NoResize")) { $win.SetAttribute("ResizeMode", "CanResize") }
    $mw = $win.GetAttribute("MinWidth");  if ($mw -and [double]$mw -gt 640) { $win.SetAttribute("MinWidth", "640") }
    $mh = $win.GetAttribute("MinHeight"); if ($mh -and [double]$mh -gt 440) { $win.SetAttribute("MinHeight", "440") }
    if ($win.HasAttribute("SizeToContent")) { [void]$win.RemoveAttribute("SizeToContent") }

    $sw = New-Object System.IO.StringWriter
    $xs = New-Object System.Xml.XmlWriterSettings
    $xs.OmitXmlDeclaration = $true; $xs.Indent = $false
    $xw = [System.Xml.XmlWriter]::Create($sw, $xs)
    $doc.Save($xw); $xw.Close()
    Set-Content $xamlFile $sw.ToString() -Encoding UTF8
}

$code = Get-Content -Raw -Encoding UTF8 $codeFile
if (-not $code.Contains("// v1.5.4 adaptive size")) {
    $m = [regex]::Match($code, 'InitializeComponent\(\);')
    if (-not $m.Success) { throw "Не найден InitializeComponent() в MainWindow.xaml.cs." }
    $clamp = @'

        // v1.5.4 adaptive size: never open larger than the visible work area.
        {
            var wa = SystemParameters.WorkArea;
            if (!double.IsNaN(Width) && Width > wa.Width - 16) Width = Math.Max(MinWidth, wa.Width - 16);
            if (!double.IsNaN(Height) && Height > wa.Height - 16) Height = Math.Max(MinHeight, wa.Height - 16);
        }
'@
    $code = $code.Insert($m.Index + $m.Length, $clamp)
    if ($code -notmatch '(?m)^\s*using System;') { $code = "using System;`r`n" + $code }
    Set-Content $codeFile $code -Encoding UTF8
}

$project = Get-Content -Raw -Encoding UTF8 $projectFile
$project = [regex]::Replace($project,'<Version>[^<]+</Version>','<Version>1.5.4</Version>')
$project = [regex]::Replace($project,'<FileVersion>[^<]+</FileVersion>','<FileVersion>1.5.4.0</FileVersion>')
Set-Content $projectFile $project -Encoding UTF8
Write-Host "NeVZapret v1.5.4 patch applied."
