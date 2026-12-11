# Ek dogrulamalar (2). Yalnizca okur.
'=== 1) Levle anahtari 5.1 de hangi sorguya donusuyor'
try { Get-WinEvent -FilterHashtable @{ LogName = 'System'; Levle = 2 } -MaxEvents 1 -ErrorAction Stop -Verbose 4>&1 | Select-Object -First 4 | ForEach-Object { "$_" } } catch { "hata: $($_.FullyQualifiedErrorId.Split(',')[0])" }

'=== 2) Get-OlayHizli ile tum System gunlugunu gruplama suresi'
function Get-OlayHizli {
    param([string]$LogName = 'System', [string]$XPath = '*', [switch]$Mesajli)
    $sorgu = [System.Diagnostics.Eventing.Reader.EventLogQuery]::new(
        $LogName, [System.Diagnostics.Eventing.Reader.PathType]::LogName, $XPath)
    $sorgu.ReverseDirection = $true
    $okuyucu = [System.Diagnostics.Eventing.Reader.EventLogReader]::new($sorgu)
    try {
        while ($null -ne ($olay = $okuyucu.ReadEvent())) {
            try {
                $nesne = [ordered]@{ Zaman = $olay.TimeCreated; Id = $olay.Id; Saglayici = $olay.ProviderName; Seviye = $olay.Level }
                [pscustomobject]$nesne
            } finally { $olay.Dispose() }
        }
    } finally { $okuyucu.Dispose() }
}
$null = Get-OlayHizli | Group-Object Saglayici, Id   # isinma
foreach ($i in 1..3) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $g = Get-OlayHizli | Group-Object Saglayici, Id
    $sw.Stop()
    "tur ${i}: $([math]::Round($sw.Elapsed.TotalMilliseconds)) ms, $($g.Count) grup"
}

'=== 3) Cokmeden onceki oturumda Hata/Kritik olaylar (17:23:58 - 17:28:04)'
$bas = [datetime]'2026-12-05 17:23:58'; $son = [datetime]'2026-12-05 17:28:04'
Get-WinEvent -FilterHashtable @{ LogName = 'System', 'Application'; Level = 1, 2; StartTime = $bas; EndTime = $son } -ErrorAction SilentlyContinue |
    Where-Object TimeCreated -lt $son | Sort-Object TimeCreated |
    Select-Object TimeCreated, LogName, Id, ProviderName, Level | Format-Table -AutoSize | Out-String -Width 160
