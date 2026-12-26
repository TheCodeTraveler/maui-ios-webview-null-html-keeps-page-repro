# Runs every case: Windows clears the web view for null and for an empty string
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force results | Out-Null
$exe = (Get-ChildItem -Recurse -Filter Repro.exe bin/Release | Select-Object -First 1).FullName

$expected = [ordered]@{
	'null' = 'cleared=yes'
	'empty' = 'cleared=yes'
	'workaround' = 'cleared=yes'
}
$failed = $false

foreach ($case in $expected.Keys) {
	$log = Join-Path $PWD "results/windows-$case.log"
	$env:REPRO_CASE = $case
	$env:REPRO_LOG = $log
	# Every case starts fresh
	$env:WEBVIEW2_USER_DATA_FOLDER = Join-Path ([System.IO.Path]::GetTempPath()) "htmlrepro-$case-$([guid]::NewGuid())"
	$app = Start-Process $exe -PassThru

	foreach ($attempt in 1..90) {
		Start-Sleep -Seconds 1
		if ($app.HasExited -or ((Test-Path $log) -and (Select-String -Path $log -SimpleMatch "case=$case DONE" -Quiet))) { break }
	}

	$text = if (Test-Path $log) { Get-Content $log -Raw } else { '' }
	$actual = if ($text -match "case=$case OPEN text=`"This is the article" -and $text -match "case=$case DONE (cleared=(yes|no))") { $Matches[1] } else { 'unknown' }

	if (-not $app.HasExited) { Stop-Process -Id $app.Id -Force }

	Write-Host "--- $case"
	Write-Host $text
	"RESULT windows case=$case $actual, expected $($expected[$case])" | Tee-Object -FilePath results/windows-results.txt -Append
	if ($actual -ne $expected[$case]) { $failed = $true }
}

if ($failed) { exit 1 }
