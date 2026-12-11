# Denetim sonrasi ek dogrulamalar. Yalnizca okur.

'=== 1) 23 Id tek basina ve baska anahtarla'
$idler = @(7040) + (60001..60040)
foreach ($n in 22, 23) {
    $secim = $idler[0..($n - 1)]
    foreach ($ek in 'yok', 'Level', 'ProviderName', 'StartTime') {
        $h = @{ LogName = 'System'; Id = $secim }
        switch ($ek) {
            'Level'        { $h.Level = 4 }
            'ProviderName' { $h.ProviderName = 'Service Control Manager' }
            'StartTime'    { $h.StartTime = (Get-Date).AddDays(-60) }
        }
        try {
            $r = @(Get-WinEvent -FilterHashtable $h -MaxEvents 5 -ErrorAction Stop)
            "$n Id + ${ek}: $($r.Count) olay"
        } catch { "$n Id + ${ek}: $($_.FullyQualifiedErrorId.Split(',')[0])" }
    }
}

'=== 2) Yanlis yazilmis anahtar'
try {
    Get-WinEvent -FilterHashtable @{ LogName = 'System'; Levle = 2 } -MaxEvents 1 -ErrorAction Stop | Out-Null
    'Levle=2: okundu'
} catch { "Levle=2: $($_.FullyQualifiedErrorId.Split(',')[0])" }

'=== 3) SCM araligi saglayici filtresiyle'
$xp = "*[System[Provider[@Name='Service Control Manager'] and EventID>=7000 and EventID<=7050]]"
$a = @(Get-WinEvent -LogName System -FilterXPath $xp -ErrorAction SilentlyContinue)
"XPath araligi (SCM): $($a.Count)"
$liste = 7000..7050
$p = for ($i = 0; $i -lt $liste.Count; $i += 20) {
    $son = [math]::Min($i + 19, $liste.Count - 1)
    Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Service Control Manager'; Id = $liste[$i..$son] } -ErrorAction SilentlyContinue
}
"Parcali (SCM): $(@($p).Count)"

'=== 4) 6008 parametre saati ile olay zamani'
Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 6008 } -ErrorAction SilentlyContinue | ForEach-Object {
    $b = [byte[]]$_.Properties[7].Value
    $yerel = [datetime]::new([BitConverter]::ToUInt16($b, 0), [BitConverter]::ToUInt16($b, 2), [BitConverter]::ToUInt16($b, 6),
        [BitConverter]::ToUInt16($b, 8), [BitConverter]::ToUInt16($b, 10), [BitConverter]::ToUInt16($b, 12))
    '{0:yyyy-MM-dd HH:mm:ss} yazildi | parametredeki zaman {1:yyyy-MM-dd HH:mm:ss}' -f $_.TimeCreated, $yerel
}

'=== 5) Son cokmeden onceki son olaylar'
$cokme = Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 41 } -MaxEvents 1
$acilis = Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-General'; Id = 12; EndTime = $cokme.TimeCreated } -MaxEvents 1
"41: $($cokme.TimeCreated)  acilis (Kernel-General 12): $($acilis.TimeCreated)"
Get-WinEvent -FilterHashtable @{ LogName = 'System', 'Application'; StartTime = $acilis.TimeCreated.AddMinutes(-30); EndTime = $acilis.TimeCreated.AddSeconds(-1) } -ErrorAction SilentlyContinue |
    Sort-Object TimeCreated -Descending | Select-Object -First 8 TimeCreated, LogName, Id, ProviderName, Level |
    Format-Table -AutoSize | Out-String -Width 160

'=== 6) LevelDisplayName istisnasi (tum System)'
$say = 0
foreach ($o in Get-WinEvent -LogName System) { try { $null = $o.LevelDisplayName } catch { $say++ } }
"istisna: $say"
