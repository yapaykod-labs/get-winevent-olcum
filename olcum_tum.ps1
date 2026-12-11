# Where-Object yolunun neden yavas oldugunu ayirmak icin: tum System gunlugunu
# mesajli ve mesajsiz okumak. Yalnizca okur.
param([int]$Tekrar = 3, [string]$Cikti = (Join-Path $PSScriptRoot 'sonuclar'))
New-Item -ItemType Directory -Force -Path $Cikti | Out-Null

function Oku([bool]$Mesajli) {
    $sorgu = [System.Diagnostics.Eventing.Reader.EventLogQuery]::new(
        'System', [System.Diagnostics.Eventing.Reader.PathType]::LogName, '*')
    $okuyucu = [System.Diagnostics.Eventing.Reader.EventLogReader]::new($sorgu)
    $adet = 0
    try {
        while ($null -ne ($k = $okuyucu.ReadEvent())) {
            if ($Mesajli) { $null = $k.FormatDescription() }
            $adet++
            $k.Dispose()
        }
    } finally { $okuyucu.Dispose() }
    $adet
}

$satirlar = foreach ($m in $false, $true) {
    $null = Oku $m   # isinma
    $sureler = for ($i = 0; $i -lt $Tekrar; $i++) {
        $sw = [Diagnostics.Stopwatch]::StartNew(); $adet = Oku $m; $sw.Stop()
        $sw.Elapsed.TotalMilliseconds
    }
    $s = $sureler | Sort-Object
    [pscustomobject]@{
        Yontem   = if ($m) { 'EventLogReader tum gunluk (mesajli)' } else { 'EventLogReader tum gunluk (mesajsiz)' }
        Adet     = $adet
        MedyanMs = [math]::Round($s[[int][math]::Floor($s.Count / 2)], 1)
    }
}
$satirlar | Format-Table -AutoSize | Out-String -Width 200 | Tee-Object -Variable metin
$metin | Set-Content -Encoding UTF8 (Join-Path $Cikti 'olcum_tum.txt')
