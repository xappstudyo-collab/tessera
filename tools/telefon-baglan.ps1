# Telefona kablosuz baglanir. Port degisse de kendi bulur.
#
# Neden gerekli: Android'in "Kablosuz hata ayiklama" ozelligi her
# kapanip acilista RASTGELE bir port seciyor. Elle yazilan port bu yuzden
# bir sure sonra tutmuyor. Bu betik portu mDNS duyurusundan okuyor.
#
# Basarili her baglantidan sonra adresi tools\.telefon-adresi dosyasina
# yaziyor ve bir dahakine once onu deniyor: `adb tcpip 5555` ile port
# sabitlendiyse bu yol aninda tutuyor. Dosya depoya girmiyor -- ev agindaki
# IP herkese acik bir depoda isi olmayan bir ayrinti.
#
# Kullanim:  powershell -ExecutionPolicy Bypass -File tools\telefon-baglan.ps1
#            powershell -ExecutionPolicy Bypass -File tools\telefon-baglan.ps1 -Adres 192.168.x.x:5555

param([string]$Adres)

$ErrorActionPreference = 'Stop'
$adb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'
if (-not (Test-Path $adb)) { throw "adb bulunamadi: $adb" }

$kayit = Join-Path $PSScriptRoot '.telefon-adresi'

function Test-Connected {
    $lines = & $adb devices | Select-Object -Skip 1
    foreach ($l in $lines) { if ($l -match '\sdevice$') { return ($l -split '\s+')[0] } }
    return $null
}

function Save-Adres([string]$a) {
    if ($a -match '^\d+\.\d+\.\d+\.\d+:\d+$') { Set-Content -Path $kayit -Value $a -Encoding ascii }
}

$already = Test-Connected
if ($already) { Write-Host "Zaten bagli: $already"; Save-Adres $already; exit 0 }

# 1) Bilinen adres: parametreden, yoksa son basarili baglantidan
if (-not $Adres -and (Test-Path $kayit)) { $Adres = (Get-Content $kayit -First 1).Trim() }
if ($Adres) {
    & $adb connect $Adres *> $null
    $d = Test-Connected
    if ($d) { Write-Host "Bagli (bilinen adres): $d" -ForegroundColor Green; exit 0 }
}

# 2) mDNS duyurusundan guncel portu bul
Write-Host "Telefon araniyor..."
& $adb mdns check *> $null
$found = $null
for ($i = 0; $i -lt 10 -and -not $found; $i++) {
    foreach ($line in (& $adb mdns services)) {
        if ($line -match '_adb-tls-connect\._tcp\s+(\d+\.\d+\.\d+\.\d+:\d+)') {
            $found = $Matches[1]
            break
        }
    }
    if (-not $found) { Start-Sleep -Milliseconds 700 }
}

if (-not $found) {
    Write-Host ""
    Write-Host "Telefon bulunamadi." -ForegroundColor Yellow
    Write-Host "Telefonda: Ayarlar > Gelistirici secenekleri > Kablosuz hata ayiklama -> ACIK"
    Write-Host "Ayni Wi-Fi aginda olmaliniz."
    Write-Host "Adresi biliyorsaniz: -Adres 192.168.x.x:PORT"
    exit 1
}

Write-Host "Bulundu: $found"
& $adb connect $found *> $null
$d = Test-Connected
if ($d) {
    Write-Host "Bagli: $d" -ForegroundColor Green
    Save-Adres $found
} else {
    Write-Host "Baglanilamadi. Telefonda kablosuz hata ayiklamayi kapatip acin." -ForegroundColor Yellow
    exit 1
}
