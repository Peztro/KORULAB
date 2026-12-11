# Compila Korulab firmada para producción y la envía por Firebase App
# Distribution a los teléfonos de prueba. Uso, desde la carpeta korulab:
#
#   .\distribuir.ps1 -Notas "Qué cambió en esta versión"
#
# Opcional: -Grupo otro_grupo (por defecto "testers"), -SinSubir (solo
# compila, por ejemplo para revisar el APK antes).
#
# Requisitos (una sola vez): android/key.properties con la clave de firma,
# Firebase CLI instalada y con sesión ("firebase login"), y el grupo de
# probadores creado en Firebase. Ver documentacion/DESARROLLO.md.

param(
    [Parameter(Mandatory = $true)]
    [string]$Notas,
    [string]$Grupo = 'testers',
    [switch]$SinSubir
)

$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

# ID de la app Android en Firebase (no es secreto).
$appFirebase = '1:753052429326:android:4d3d7399b856d49cd1205f'
$apk = 'build\app\outputs\flutter-apk\app-release.apk'

if (-not (Test-Path 'android\key.properties')) {
    throw 'Falta android\key.properties: sin la clave de producción los teléfonos no aceptarían las actualizaciones. Ver documentacion\DESARROLLO.md.'
}
if (-not $SinSubir -and -not (Get-Command firebase -ErrorAction SilentlyContinue)) {
    throw 'Falta Firebase CLI. Instálala con: npm install -g firebase-tools'
}

# 1. Sube el número de compilación (version: 1.0.0+5 -> 1.0.0+6). Los
#    teléfonos solo instalan una actualización si este número es mayor.
$utf8 = New-Object System.Text.UTF8Encoding($false)
$rutaPubspec = Join-Path $PSScriptRoot 'pubspec.yaml'
$pubspec = [System.IO.File]::ReadAllText($rutaPubspec, $utf8)
$coincidencia = [regex]::Match($pubspec, '(?m)^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$')
if (-not $coincidencia.Success) { throw 'No encontré la línea "version: x.y.z+n" en pubspec.yaml.' }
$nombre = $coincidencia.Groups[1].Value
$numero = [int]$coincidencia.Groups[2].Value + 1
$pubspec = $pubspec.Remove($coincidencia.Index, $coincidencia.Length).Insert(
    $coincidencia.Index, "version: $nombre+$numero")
[System.IO.File]::WriteAllText($rutaPubspec, $pubspec, $utf8)
Write-Host "Versión $nombre ($numero)" -ForegroundColor Green

# 2. Compila firmada para producción.
flutter build apk --release
if ($LASTEXITCODE -ne 0) { throw 'La compilación falló.' }

if ($SinSubir) {
    Write-Host "APK listo en $apk (no se subió)." -ForegroundColor Green
    return
}

# 3. Envía la versión a los probadores del grupo.
firebase appdistribution:distribute $apk `
    --app $appFirebase `
    --groups $Grupo `
    --release-notes "$Notas"
if ($LASTEXITCODE -ne 0) { throw 'No se pudo subir a Firebase App Distribution.' }

Write-Host "Listo: versión $nombre ($numero) enviada al grupo '$Grupo'." -ForegroundColor Green
Write-Host 'Recuerda subir el cambio de versión a GitHub (pubspec.yaml).'
