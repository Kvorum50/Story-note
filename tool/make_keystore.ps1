# Создаёт ключ для подписи release-сборки и файл android/key.properties.
#
# Запуск (из корня проекта):
#   powershell -ExecutionPolicy Bypass -File .\tool\make_keystore.ps1
#
# Файлы android/release.jks и android/key.properties попадают в .gitignore,
# поэтому ключ не уйдёт в репозиторий. Для CI положите содержимое ключа
# (base64) и пароли в GitHub Secrets — см. раздел «Подпись release» в README.

param(
    [string]$Alias = 'storynotes',
    [string]$StorePassword = '',
    [string]$KeyPassword = '',
    [string]$DName = 'CN=StoryNotes, OU=Writer, O=Kvorum, L=Home, C=RU'
)

$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$androidDir = Join-Path $root 'android'
$storeFile = Join-Path $androidDir 'release.jks'
$propsFile = Join-Path $androidDir 'key.properties'

if (-not (Test-Path $androidDir)) {
    throw "Не найдена папка android/. Сначала выполните tool/setup_android.ps1."
}

if (Test-Path $storeFile) {
    throw "Ключ уже существует: $storeFile. Удалите его вручную, если нужен новый."
}

if (-not $StorePassword) {
    $StorePassword = Read-Host 'Пароль хранилища ключей (storePassword)'
}
if (-not $KeyPassword) {
    $KeyPassword = Read-Host 'Пароль ключа (keyPassword, Enter — как у хранилища)'
    if (-not $KeyPassword) { $KeyPassword = $StorePassword }
}

$keytool = Join-Path $env:JAVA_HOME 'bin\keytool.exe'
if (-not (Test-Path $keytool)) {
    $cmd = Get-Command keytool.exe -ErrorAction SilentlyContinue
    if ($cmd) {
        $keytool = $cmd.Source
    } else {
        throw 'keytool не найден. Установите JDK 17 и задайте JAVA_HOME.'
    }
}

& $keytool -genkeypair -v `
    -keystore $storeFile `
    -alias $Alias `
    -keyalg RSA -keysize 2048 -validity 10000 `
    -storepass $StorePassword `
    -keypass $KeyPassword `
    -dname $DName

if ($LASTEXITCODE -ne 0) {
    throw "keytool завершился с кодом $LASTEXITCODE"
}

$lines = @(
    'storeFile=release.jks',
    "storePassword=$StorePassword",
    "keyPassword=$KeyPassword",
    "keyAlias=$Alias"
)
[System.IO.File]::WriteAllLines($propsFile, $lines, [System.Text.UTF8Encoding]::new($false))

Write-Host ''
Write-Host 'Готово:'
Write-Host "  ключ:    $storeFile"
Write-Host "  пароли:  $propsFile (не добавляйте в git)"
Write-Host ''
Write-Host 'Теперь flutter build apk --release подпишет APK этим ключом.'
Write-Host 'Для CI закодируйте ключ: '
Write-Host ('  [Convert]::ToBase64String([IO.File]::ReadAllBytes("' + $storeFile + '"))')
