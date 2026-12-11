# Sorun giderme receteleri. Yalnizca okur; disa aktarma gecici klasore yapilir ve silinir.

function ConvertTo-OlayVerisi {
    # EventData icindeki adli alanlari nesneye cevirir
    param([Parameter(ValueFromPipeline)] $Olay)
    process {
        $xml = [xml]$Olay.ToXml()
        $alanlar = [ordered]@{
            Zaman = $Olay.TimeCreated
            Id    = $Olay.Id
        }
        $sira = 0
        foreach ($d in $xml.Event.EventData.Data) {
            $ad = if ($d.Name) { $d.Name } else { "Alan$sira" }
            $alanlar[$ad] = $d.'#text'
            $sira++
        }
        [pscustomobject]$alanlar
    }
}

'=== 1074: kim, hangi programla kapatti'
Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 1074 } -MaxEvents 3 |
    ForEach-Object {
        [pscustomobject]@{
            Zaman    = $_.TimeCreated
            Program  = $_.Properties[0].Value
            Neden    = $_.Properties[2].Value
            Tur      = $_.Properties[4].Value
            Kullanici = $_.Properties[6].Value
        }
    } | Format-Table -AutoSize | Out-String -Width 220

'=== 1074 ham alan adlari'
Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 1074 } -MaxEvents 1 |
    ConvertTo-OlayVerisi | Format-List | Out-String -Width 220

'=== 41: Kernel-Power ayrintilari'
Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 41 } -MaxEvents 3 |
    ConvertTo-OlayVerisi |
    Select-Object Zaman, BugcheckCode, PowerButtonTimestamp, SleepInProgress, Checkpoint |
    Format-Table -AutoSize | Out-String -Width 220

'=== 6005/6006/6008 zaman cizelgesi (son 8)'
Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'EventLog'; Id = 6005, 6006, 6008 } -MaxEvents 8 |
    Select-Object TimeCreated, Id, @{ n = 'Anlam'; e = {
        switch ($_.Id) { 6005 { 'Olay gunlugu basladi (acilis)' } 6006 { 'Temiz kapanis' } 6008 { 'Beklenmedik kapanis' } } } } |
    Format-Table -AutoSize | Out-String -Width 220

'=== Uygulama cokmeleri (Application 1000), son 30 gun, uygulamaya gore'
$cokme = Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'Application Error'; Id = 1000; StartTime = (Get-Date).AddDays(-30) } -ErrorAction SilentlyContinue
$cokme | ForEach-Object { $_.Properties[0].Value } | Group-Object | Sort-Object Count -Descending |
    Select-Object -First 5 Count, Name | Format-Table -AutoSize | Out-String -Width 220

'=== Servis hatalari (7000, 7031, 7034), son 30 gun'
Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Service Control Manager'; Id = 7000, 7031, 7034; StartTime = (Get-Date).AddDays(-30) } -ErrorAction SilentlyContinue |
    Group-Object Id | Select-Object Count, Name | Format-Table -AutoSize | Out-String -Width 220

'=== Security gunlugu (yonetici olmadan)'
try {
    Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = 4624 } -MaxEvents 1 -ErrorAction Stop | Out-Null
    'okundu'
} catch {
    '{0}: {1}' -f $_.Exception.GetType().FullName, $_.Exception.Message
}

'=== Eslesme olmayinca'
try {
    Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 65000 } -ErrorAction Stop
} catch {
    '{0} | {1}' -f $_.FullyQualifiedErrorId, $_.Exception.Message
}
$bos = Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 65000 } -ErrorAction SilentlyContinue
"SilentlyContinue ile sonuc: [$bos] sayi: $(@($bos).Count)"

'=== Disa aktar ve -Path ile oku (gecici klasor)'
$gecici = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid())
New-Item -ItemType Directory -Path $gecici | Out-Null
try {
    $dosya = Join-Path $gecici 'system-son7gun.evtx'
    wevtutil epl System $dosya "/q:*[System[TimeCreated[timediff(@SystemTime) <= 604800000]]]"
    "wevtutil cikis kodu: $LASTEXITCODE"
    $arsiv = Get-WinEvent -Path $dosya
    "Arsivdeki olay: $($arsiv.Count)"
    $kritik = Get-WinEvent -FilterHashtable @{ Path = $dosya; Level = 1, 2 } -ErrorAction SilentlyContinue
    "Arsivde Kritik+Hata: $(@($kritik).Count)"
} finally {
    Remove-Item -LiteralPath $gecici -Recurse -Force
}
