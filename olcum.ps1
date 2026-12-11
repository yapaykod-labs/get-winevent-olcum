# Ayni soruyu farkli filtre yontemleriyle soran olcum betigi.
# Yalnizca okur; hicbir ayari degistirmez. Windows PowerShell 5.1 ile calistirildi.
param(
    [int]$Tekrar = 7,
    [string]$Cikti = (Join-Path $PSScriptRoot 'sonuclar')
)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force -Path $Cikti | Out-Null

function Olc {
    param([string]$Senaryo, [string]$Yontem, [scriptblock]$Is)
    $sureler = @()
    $adet = 0
    for ($i = 0; $i -le $Tekrar; $i++) {
        $sw = [Diagnostics.Stopwatch]::StartNew()
        $sonuc = @(& $Is)
        $sw.Stop()
        if ($i -eq 0) { continue }   # ilk tur isinma, sayilmaz
        $sureler += $sw.Elapsed.TotalMilliseconds
        $adet = $sonuc.Count
    }
    $sirali = $sureler | Sort-Object
    $orta = $sirali[[int][math]::Floor($sirali.Count / 2)]
    [pscustomobject]@{
        Senaryo = $Senaryo
        Yontem  = $Yontem
        Adet    = $adet
        MedyanMs = [math]::Round($orta, 1)
        EnAzMs  = [math]::Round($sirali[0], 1)
        EnCokMs = [math]::Round($sirali[-1], 1)
    }
}

$baslangic = (Get-Date).AddDays(-7)
$xpZaman = [int]((Get-Date) - $baslangic).TotalMilliseconds
$sonuclar = @()

# Senaryo A: son 7 gunun Kritik (1) ve Hata (2) olaylari
$sonuclar += Olc 'A: 7 gun, Kritik+Hata' 'Where-Object' {
    Get-WinEvent -LogName System |
        Where-Object { $_.Level -in 1, 2 -and $_.TimeCreated -ge $baslangic }
}
$sonuclar += Olc 'A: 7 gun, Kritik+Hata' 'FilterHashtable' {
    Get-WinEvent -FilterHashtable @{ LogName = 'System'; Level = 1, 2; StartTime = $baslangic } -ErrorAction SilentlyContinue
}
$sonuclar += Olc 'A: 7 gun, Kritik+Hata' 'FilterXPath' {
    Get-WinEvent -LogName System -FilterXPath "*[System[(Level=1 or Level=2) and TimeCreated[timediff(@SystemTime) <= $xpZaman]]]" -ErrorAction SilentlyContinue
}
$sonuclar += Olc 'A: 7 gun, Kritik+Hata' 'Get-EventLog' {
    # Klasik API Kritik seviyesini ayri tanimaz; Error ile karsilastirilir
    Get-EventLog -LogName System -EntryType Error -After $baslangic
}

# Senaryo B: kapanma/yeniden baslama olaylari (nadir), tum gecmis
$sonuclar += Olc 'B: 41/1074/6008 tum gecmis' 'Where-Object' {
    Get-WinEvent -LogName System | Where-Object { $_.Id -in 41, 1074, 6008 }
}
$sonuclar += Olc 'B: 41/1074/6008 tum gecmis' 'FilterHashtable' {
    Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 41, 1074, 6008 } -ErrorAction SilentlyContinue
}
$sonuclar += Olc 'B: 41/1074/6008 tum gecmis' 'FilterXPath' {
    Get-WinEvent -LogName System -FilterXPath '*[System[(EventID=41 or EventID=1074 or EventID=6008)]]' -ErrorAction SilentlyContinue
}
$sonuclar += Olc 'B: 41/1074/6008 tum gecmis' 'FilterXml' {
    $xml = @'
<QueryList>
  <Query Id="0" Path="System">
    <Select Path="System">*[System[(EventID=41 or EventID=1074 or EventID=6008)]]</Select>
  </Query>
</QueryList>
'@
    Get-WinEvent -FilterXml $xml -ErrorAction SilentlyContinue
}

# Senaryo C: cok sonuc donen sorgu (HttpService 113/114), mesaj maliyeti
$sonuclar += Olc 'C: 113/114 (cok sonuc)' 'FilterHashtable (Get-WinEvent)' {
    Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 113, 114 } -ErrorAction SilentlyContinue
}
$sonuclar += Olc 'C: 113/114 (cok sonuc)' 'EventLogReader (mesajsiz)' {
    $sorgu = [System.Diagnostics.Eventing.Reader.EventLogQuery]::new(
        'System', [System.Diagnostics.Eventing.Reader.PathType]::LogName,
        '*[System[(EventID=113 or EventID=114)]]')
    $okuyucu = [System.Diagnostics.Eventing.Reader.EventLogReader]::new($sorgu)
    try {
        while ($null -ne ($k = $okuyucu.ReadEvent())) {
            [pscustomobject]@{ Id = $k.Id; Zaman = $k.TimeCreated }
            $k.Dispose()
        }
    } finally { $okuyucu.Dispose() }
}
$sonuclar += Olc 'C: 113/114 (cok sonuc)' 'EventLogReader (mesajli)' {
    $sorgu = [System.Diagnostics.Eventing.Reader.EventLogQuery]::new(
        'System', [System.Diagnostics.Eventing.Reader.PathType]::LogName,
        '*[System[(EventID=113 or EventID=114)]]')
    $okuyucu = [System.Diagnostics.Eventing.Reader.EventLogReader]::new($sorgu)
    try {
        while ($null -ne ($k = $okuyucu.ReadEvent())) {
            [pscustomobject]@{ Id = $k.Id; Zaman = $k.TimeCreated; Mesaj = $k.FormatDescription() }
            $k.Dispose()
        }
    } finally { $okuyucu.Dispose() }
}

$log = Get-WinEvent -ListLog System
$ortam = [ordered]@{
    PowerShell = $PSVersionTable.PSVersion.ToString()
    Isletim    = (Get-CimInstance Win32_OperatingSystem).Caption
    Surum      = [Environment]::OSVersion.Version.ToString()
    Islemci    = (Get-CimInstance Win32_Processor).Name.Trim()
    Kultur     = (Get-Culture).Name
    SystemKayit = $log.RecordCount
    Tekrar     = $Tekrar
    Tarih      = (Get-Date).ToString('yyyy-MM-dd HH:mm')
}
$ortam.GetEnumerator() | ForEach-Object { '{0}: {1}' -f $_.Key, $_.Value } |
    Set-Content -Encoding UTF8 (Join-Path $Cikti 'ortam.txt')
$sonuclar | Export-Csv -NoTypeInformation -Encoding UTF8 (Join-Path $Cikti 'olcum.csv')
$sonuclar | Format-Table -AutoSize | Out-String -Width 200 |
    Set-Content -Encoding UTF8 (Join-Path $Cikti 'olcum.txt')
Get-Content (Join-Path $Cikti 'ortam.txt')
Get-Content (Join-Path $Cikti 'olcum.txt')
