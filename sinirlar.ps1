# FilterHashtable/XPath sinirlari ve yaniltici hata mesajlari. Yalnizca okur.

'=== 1) FilterHashtable Id listesinin uzunlugu'
# 7040 bu makinede binlerce kez var; geri kalanlar olmayan sahte numaralar
$idler = @(7040) + (60001..60040)
foreach ($n in 22, 23, 24, 30) {
    $secim = $idler[0..($n - 1)]
    try {
        $r = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = $secim } -MaxEvents 5 -ErrorAction Stop)
        "Hashtable, $n Id -> $($r.Count) olay"
    } catch {
        "Hashtable, $n Id -> $($_.FullyQualifiedErrorId.Split(',')[0])"
    }
}

'=== 2) Ayni listeyi elle XPath ile yazinca'
foreach ($n in 23, 24) {
    $secim = $idler[0..($n - 1)]
    $xp = '*[System[(' + (($secim | ForEach-Object { "EventID=$_" }) -join ' or ') + ')]]'
    try {
        $r = @(Get-WinEvent -LogName System -FilterXPath $xp -MaxEvents 5 -ErrorAction Stop)
        "XPath, $n Id -> $($r.Count) olay"
    } catch {
        "XPath, $n Id -> $($_.Exception.Message)"
    }
}

'=== 3) Aralik ve parcalama ile ayni sonuc'
$aralik = @(Get-WinEvent -LogName System -FilterXPath '*[System[EventID>=7000 and EventID<=7050]]' -ErrorAction SilentlyContinue)
"XPath araligi 7000-7050: $($aralik.Count)"
$liste = 7000..7050
$parcali = for ($i = 0; $i -lt $liste.Count; $i += 20) {
    $son = [math]::Min($i + 19, $liste.Count - 1)
    Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = $liste[$i..$son] } -ErrorAction SilentlyContinue
}
"20'lik parcalarla Hashtable: $(@($parcali).Count)"

'=== 4) Yonetici olmadan Security gunlugu'
$yonetici = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
"Yonetici mi: $yonetici"
try {
    Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = 4624 } -MaxEvents 1 -ErrorAction Stop | Out-Null
    'Hashtable: okundu'
} catch { "Hashtable: $($_.Exception.Message)" }
try {
    Get-WinEvent -LogName Security -MaxEvents 1 -ErrorAction Stop | Out-Null
    '-LogName: okundu'
} catch { "-LogName: $($_.Exception.GetType().Name): $($_.Exception.Message)" }

'=== 5) 6008 olayindaki tarih metni'
$e = Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 6008 } -MaxEvents 1 -ErrorAction SilentlyContinue
if ($e) {
    $metin = [string]$e.Properties[1].Value
    'Karakter kodlari: ' + (($metin.ToCharArray() | ForEach-Object { '{0:X4}' -f [int]$_ }) -join ' ')
    try { [datetime]::Parse($metin) | Out-Null; 'Parse: basarili' } catch { 'Parse: basarisiz' }
    $temiz = $metin -replace "[$([char]0x200E)$([char]0x200F)]", ''
    'Temizlenmis: ' + [datetime]::ParseExact("$temiz $($e.Properties[0].Value)", 'd.M.yyyy HH:mm:ss', [Globalization.CultureInfo]'tr-TR').ToString('yyyy-MM-dd HH:mm:ss')
    'Olay kaydedilme zamani (acilis): ' + $e.TimeCreated.ToString('yyyy-MM-dd HH:mm:ss')
}
