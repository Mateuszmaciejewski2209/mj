# Ustawia klucze API GD-Sync w zmiennych srodowiskowych uzytkownika (Windows).
# GD-Sync czyta je sam (GDSYNC_PUBLIC_KEY, GDSYNC_PRIVATE_KEY), gdy nie ma pliku
# addons/GD-Sync/keys.cfg. Klucze nie trafiaja wtedy do repo.
#
# Uruchom dwuklikiem ustaw-klucze-gdsync.bat albo:
#   powershell -ExecutionPolicy Bypass -File tools\ustaw-klucze-gdsync.ps1
# Usuniecie kluczy:
#   powershell -ExecutionPolicy Bypass -File tools\ustaw-klucze-gdsync.ps1 -Usun

param([switch]$Usun)

$pubName = "GDSYNC_PUBLIC_KEY"
$privName = "GDSYNC_PRIVATE_KEY"

if ($Usun) {
    [Environment]::SetEnvironmentVariable($pubName, $null, "User")
    [Environment]::SetEnvironmentVariable($privName, $null, "User")
    Write-Host "Usunieto klucze GD-Sync ze zmiennych srodowiskowych."
    exit 0
}

if ([Environment]::GetEnvironmentVariable($pubName, "User")) {
    Write-Host "Klucze GD-Sync sa juz ustawione. Podanie nowych nadpisze stare."
}
Write-Host "Klucze znajdziesz w panelu gd-sync.com. Wklej je ponizej (prawy klik = wklej)."
$public = Read-Host "Public Key"
$secure = Read-Host "Private Key (nie bedzie widoczny)" -AsSecureString
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
$private = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)

if ([string]::IsNullOrWhiteSpace($public) -or [string]::IsNullOrWhiteSpace($private)) {
    Write-Host "Pusty klucz - nic nie zmieniono."
    exit 1
}

[Environment]::SetEnvironmentVariable($pubName, $public.Trim(), "User")
[Environment]::SetEnvironmentVariable($privName, $private.Trim(), "User")
Write-Host ""
Write-Host "Zapisano klucze GD-Sync."
Write-Host "Teraz zamknij CALKOWICIE Steam (Steam -> Wyjdz) i Godota, potem uruchom je ponownie."
Write-Host "W menu gry przyciski 'online' powinny byc juz aktywne."

$cfg = Join-Path $PSScriptRoot "..\addons\GD-Sync\keys.cfg"
if (Test-Path $cfg) {
    Write-Host ""
    Write-Host "Uwaga: istnieje addons\GD-Sync\keys.cfg - ma pierwszenstwo przed zmiennymi."
    Write-Host "Jesli sa w nim stare albo puste klucze, usun ten plik."
}
