param (
    [string]$Goals = "clean test"
)

$ErrorActionPreference = 'Stop'
$projectDir = $PSScriptRoot
$jdkDir = Join-Path $projectDir '.tools\jdk-21'
$mavenDir = Join-Path $projectDir '.tools\maven'
$localMvn = Join-Path $mavenDir 'bin\mvn.cmd'

# Prefer an existing project-local toolchain when present; otherwise use PATH.
if (Test-Path (Join-Path $jdkDir 'bin\java.exe')) {
    $env:JAVA_HOME = $jdkDir
    $env:PATH = "$jdkDir\bin;$env:PATH"
}

if (Test-Path $localMvn) {
    $mvnCmd = $localMvn
} else {
    $mvnCmd = (Get-Command mvn -ErrorAction Stop).Source
}

$null = Get-Command java -ErrorAction Stop
$goalArgs = $Goals -split '\s+' | Where-Object { $_ }

Push-Location (Join-Path $projectDir 'backend')
try {
    & $mvnCmd @goalArgs
    $mavenExitCode = $LASTEXITCODE
} finally {
    Pop-Location
}

exit $mavenExitCode
