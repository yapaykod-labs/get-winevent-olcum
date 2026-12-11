# Turkce Windows'ta yerellestirilmis alanlarin davranisi. Yalnizca okur.
$son30 = (Get-Date).AddDays(-30)
$olaylar = Get-WinEvent -FilterHashtable @{ LogName = 'System'; Level = 1, 2, 3; StartTime = $son30 } -ErrorAction SilentlyContinue

'--- Level ve LevelDisplayName eslesmesi'
$olaylar | Group-Object Level | Sort-Object Name | ForEach-Object {
    $ad = try { $_.Group[0].LevelDisplayName } catch { '<istisna>' }
    '{0} -> {1} ({2} olay)' -f $_.Name, $ad, $_.Count
}

'--- Ingilizce adla filtre'
$ing = @($olaylar | Where-Object { try { $_.LevelDisplayName -eq 'Error' } catch { $false } })
"LevelDisplayName -eq 'Error': $($ing.Count)"
$sayi = @($olaylar | Where-Object Level -eq 2)
"Level -eq 2           : $($sayi.Count)"

'--- Mesajda Ingilizce kelime aramak'
$kapanma = Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = 1074 } -MaxEvents 20 -ErrorAction SilentlyContinue
"1074 olaylarindan Message -like '*restart*': $(@($kapanma | Where-Object Message -like '*restart*').Count) / $($kapanma.Count)"
"1074 olaylarindan Message -like '*yeniden*': $(@($kapanma | Where-Object Message -like '*yeniden*').Count) / $($kapanma.Count)"

'--- LevelDisplayName istisnasi veren saglayicilar'
$hatali = foreach ($o in $olaylar) {
    try { $null = $o.LevelDisplayName } catch { $o.ProviderName }
}
$hatali | Group-Object | ForEach-Object { '{0}: {1}' -f $_.Name, $_.Count }
