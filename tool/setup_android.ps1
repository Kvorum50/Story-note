param(
    [string]$Org = 'com.storynotes'
)

$ErrorActionPreference = 'Stop'

# Скрипт можно запускать из любой папки: корень проекта — родитель tool/.
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    throw 'Flutter не найден в PATH. Установите Flutter 3.27+ и перезапустите терминал.'
}

if (-not (Test-Path (Join-Path $root 'android'))) {
    Write-Host 'Папки android нет — генерирую Android-хост во временной папке…'
    $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('storynotes-host-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        & flutter create --platforms=android --project-name story_notes --org $Org $tmp
        if ($LASTEXITCODE -ne 0) {
            throw 'flutter create завершился с ошибкой.'
        }
        Copy-Item -Path (Join-Path $tmp 'android') -Destination (Join-Path $root 'android') -Recurse -Force
    }
    finally {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
}
else {
    Write-Host 'Папка android уже существует — генерацию пропускаю.'
}

$manifest = Join-Path $root 'android\app\src\main\AndroidManifest.xml'
if (-not (Test-Path $manifest)) {
    throw "Не найден $manifest. Проверьте генерацию Android-хоста."
}

$text = Get-Content -LiteralPath $manifest -Raw
if ($text -notmatch 'android\.permission\.INTERNET') {
    $text = [regex]::Replace(
        $text,
        '<application',
        '<uses-permission android:name="android.permission.INTERNET" />' + "`r`n    " + '<application',
        1
    )
}
$text = $text -replace 'android:label="story_notes"', 'android:label="StoryNotes"'
[System.IO.File]::WriteAllText($manifest, $text, (New-Object System.Text.UTF8Encoding($false)))

& flutter pub get
if ($LASTEXITCODE -ne 0) {
    throw 'flutter pub get завершился с ошибкой.'
}

Write-Host ''
Write-Host 'Готово. Дальше:'
Write-Host '  flutter run                  — запуск на подключённом устройстве'
Write-Host '  flutter build apk --release  — сборка APK'
Write-Host ''
Write-Host 'Файл APK: build\app\outputs\flutter-apk\app-release.apk'
