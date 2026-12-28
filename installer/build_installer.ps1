$ErrorActionPreference = 'Stop'
$ProjectRoot = Split-Path -Parent $PSScriptRoot
$FlutterBat = Join-Path $ProjectRoot 'tools\flutter\bin\flutter.bat'
$IsccExe = Join-Path $ProjectRoot 'tools\innosetup\ISCC.exe'
$IssFile = Join-Path $PSScriptRoot 'lyrixa_setup.iss'
$DistDir = Join-Path $ProjectRoot 'dist'

# Ensure UTF-8 BOM on .iss for Cyrillic messages in Inno Setup
$issText = [System.IO.File]::ReadAllText($IssFile)
[System.IO.File]::WriteAllText($IssFile, $issText, [System.Text.UTF8Encoding]::new($true))

if (Test-Path $DistDir) {
    Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path $DistDir '*')
} else {
    New-Item -ItemType Directory -Force -Path $DistDir | Out-Null
}

Push-Location $ProjectRoot
try {
    Write-Host '1/4 Сборка Release-версии для Windows x64...' -ForegroundColor Cyan
    & $FlutterBat build windows --release
    if ($LASTEXITCODE -ne 0) {
        throw "Ошибка сборки Flutter Windows (код $LASTEXITCODE)"
    }

    # Remove any leftover wwbox.exe from old builds in the Release folder before packaging
    $oldExe = Join-Path $ProjectRoot 'build\windows\x64\runner\Release\wwbox.exe'
    if (Test-Path $oldExe) {
        Remove-Item -Force $oldExe
    }

    Write-Host '2/4 Создание установщика Windows (.exe) через Inno Setup...' -ForegroundColor Cyan
    & $IsccExe $IssFile
    if ($LASTEXITCODE -ne 0) {
        throw "Ошибка компиляции установщика Inno Setup (код $LASTEXITCODE)"
    }

    Write-Host '3/4 Упаковка портативной версии Windows x64 (.zip)...' -ForegroundColor Cyan
    $PortableZip = Join-Path $DistDir 'lyrixa-studio-windows-x64-portable.zip'
    Compress-Archive -Path 'build\windows\x64\runner\Release\*' -DestinationPath $PortableZip -Force

    Write-Host '4/4 Сборка установочного APK для Android...' -ForegroundColor Cyan
    & $FlutterBat build apk --release
    if ($LASTEXITCODE -ne 0) {
        throw "Ошибка сборки Android APK (код $LASTEXITCODE)"
    }
    Copy-Item -Force 'build\app\outputs\flutter-apk\app-release.apk' (Join-Path $DistDir 'lyrixa-studio-android.apk')

    Write-Host 'Готово! Релизные файлы созданы в папке dist\:' -ForegroundColor Green
    Get-ChildItem $DistDir | Select-Object Name, Length
} finally {
    Pop-Location
}
