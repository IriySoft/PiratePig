@echo off
chcp 65001 >nul
cd /d "%~dp0"

set "PORT=%~1"
if "%PORT%"=="" set "PORT=3443"

set "BUILD_DIR=Export\html5\bin"
set "CERT_DIR=%~dp0.cert"
set "PFX_PATH=%CERT_DIR%\localhost.pfx"

echo Выберите платформу:
echo   1 - fake
echo   2 - lagged (с авто-моком window.LaggedAPI)
echo   3 - youtube
set "CHOICE="
set /p "CHOICE=Введите номер [1-3] (по умолчанию 1): "
if "%CHOICE%"=="" set "CHOICE=1"

set "PLATFORM_FLAG=-DSDK_FAKE"
set "INJECT_MOCK=0"

if "%CHOICE%"=="2" goto :pick_lagged
if "%CHOICE%"=="3" goto :pick_youtube
goto :after_choice

:pick_lagged
set "PLATFORM_FLAG=-DSDK_LAGGED"
set "INJECT_MOCK=1"
goto :after_choice

:pick_youtube
set "PLATFORM_FLAG=-DSDK_YOUTUBE"
goto :after_choice

:after_choice
echo [1/4] Freeing port %PORT%...
for /f "tokens=5" %%a in ('netstat -aon ^| findstr ":%PORT% " ^| findstr "LISTENING"') do (
  taskkill /F /PID %%a >nul 2>&1
)

echo [2/4] Cleaning and building HTML5 (%PLATFORM_FLAG%)...
if exist "Export\html5" rmdir /s /q "Export\html5"
lime build html5 -clean -debug -DISF_VERBOSE_LOG %PLATFORM_FLAG%
if errorlevel 1 (
  echo [ERROR] lime build failed!
  pause
  exit /b 1
)

if not exist "%BUILD_DIR%\index.html" (
  echo [ERROR] %BUILD_DIR%\index.html not found!
  pause
  exit /b 1
)

if not "%INJECT_MOCK%"=="1" goto :skip_mock
echo Generating lagged-mock.js and injecting into index.html...
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  "$q = [char]34;" ^
  "$mockJs = 'window.LaggedAPI = window.LaggedAPI || {}; window.LaggedAPI.init = function(devId, pubId) { console.log(''[LAGGED MOCK] init:'', devId, pubId); }; window.LaggedAPI.APIAds = window.LaggedAPI.APIAds || {}; window.LaggedAPI.APIAds.show = function(onDone) { console.log(''[LAGGED MOCK] Interstitial show''); setTimeout(function() { console.log(''[LAGGED MOCK] Interstitial closed''); if (typeof onDone === ''function'') onDone(); }, 1000); }; window.LaggedAPI.GEvents = window.LaggedAPI.GEvents || {}; window.LaggedAPI.GEvents.reward = function(onCheck, onFinished) { console.log(''[LAGGED MOCK] GEvents.reward called''); if (typeof onCheck === ''function'') { onCheck(true, function() { console.log(''[LAGGED MOCK] Rewarded show started''); setTimeout(function() { console.log(''[LAGGED MOCK] Rewarded finished (true)''); if (typeof onFinished === ''function'') onFinished(true); }, 1000); }); } };';" ^
  "Set-Content -Path (Join-Path '%BUILD_DIR%' 'lagged-mock.js') -Value $mockJs -Encoding UTF8;" ^
  "$idx = Join-Path '%BUILD_DIR%' 'index.html';" ^
  "$html = Get-Content -Path $idx -Raw -Encoding UTF8;" ^
  "$tag = '  <script src=' + $q + 'lagged-mock.js' + $q + '></script>';" ^
  "if ($html -notmatch 'lagged-mock\.js') { $html = $html.Replace('</head>', $tag + [Environment]::NewLine + '</head>'); Set-Content -Path $idx -Value $html -Encoding UTF8; }"

:skip_mock
echo [3/4] Preparing certificate in CurrentUser...
if not exist "%CERT_DIR%" mkdir "%CERT_DIR%"
if not exist "%PFX_PATH%" (
  powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "$pwd = ConvertTo-SecureString 'piratepig' -AsPlainText -Force;" ^
    "$c = New-SelfSignedCertificate -DnsName 'localhost','127.0.0.1' -CertStoreLocation 'Cert:\CurrentUser\My' -KeyExportPolicy Exportable -KeySpec Signature -NotAfter (Get-Date).AddYears(2);" ^
    "Export-PfxCertificate -Cert $c -FilePath '%PFX_PATH%' -Password $pwd | Out-Null;" ^
    "Remove-Item -Path ('Cert:\CurrentUser\My\' + $c.Thumbprint) -Force;"
)

echo [4/4] Starting HTTPS server on https://localhost:%PORT%/ ...
powershell -NoExit -NoProfile -ExecutionPolicy Bypass -Command ^
  "$root = (Resolve-Path '%BUILD_DIR%').Path;" ^
  "$port = %PORT%;" ^
  "$pfxPath = '%PFX_PATH%';" ^
  "$pwd = ConvertTo-SecureString 'piratepig' -AsPlainText -Force;" ^
  "$cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($pfxPath, $pwd, [System.Security.Cryptography.X509Certificates.X509KeyStorageFlags]::Exportable);" ^
  "$mime = @{ '.html'='text/html; charset=utf-8'; '.js'='application/javascript; charset=utf-8'; '.css'='text/css; charset=utf-8'; '.json'='application/json; charset=utf-8'; '.wasm'='application/wasm'; '.png'='image/png'; '.jpg'='image/jpeg'; '.jpeg'='image/jpeg'; '.svg'='image/svg+xml'; '.mp3'='audio/mpeg'; '.ogg'='audio/ogg'; '.wav'='audio/wav'; '.ttf'='font/ttf'; '.woff'='font/woff'; '.woff2'='font/woff2' };" ^
  "$listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, $port);" ^
  "$listener.Start();" ^
  "$url = 'https://localhost:' + $port + '/';" ^
  "Write-Host ('HTTPS server running at ' + $url) -ForegroundColor Green;" ^
  "Start-Process $url;" ^
  "while ($true) {" ^
  "  $client = $listener.AcceptTcpClient();" ^
  "  try {" ^
  "    $ssl = New-Object System.Net.Security.SslStream($client.GetStream(), $false);" ^
  "    $ssl.AuthenticateAsServer($cert, $false, [System.Security.Authentication.SslProtocols]::Tls12, $false);" ^
  "    $reader = New-Object System.IO.StreamReader($ssl, [System.Text.Encoding]::ASCII);" ^
  "    $reqLine = $reader.ReadLine();" ^
  "    if (-not [string]::IsNullOrWhiteSpace($reqLine)) {" ^
  "      while ($true) { $h = $reader.ReadLine(); if ([string]::IsNullOrEmpty($h)) { break } }" ^
  "      $parts = $reqLine.Split(' ');" ^
  "      $rawPath = if ($parts.Length -ge 2) { $parts[1].Split('?')[0] } else { '/' };" ^
  "      $reqPath = [Uri]::UnescapeDataString($rawPath);" ^
  "      if ($reqPath -eq '/') { $reqPath = '/index.html' };" ^
  "      $relPath = $reqPath.TrimStart('/').Replace('/', '\');" ^
  "      $fullPath = [IO.Path]::GetFullPath((Join-Path $root $relPath));" ^
  "      if ($fullPath.StartsWith($root, [StringComparison]::OrdinalIgnoreCase) -and (Test-Path $fullPath -PathType Leaf)) {" ^
  "        $ext = [IO.Path]::GetExtension($fullPath).ToLowerInvariant();" ^
  "        $ct = if ($mime.ContainsKey($ext)) { $mime[$ext] } else { 'application/octet-stream' };" ^
  "        $bytes = [IO.File]::ReadAllBytes($fullPath);" ^
  "        $header = \"HTTP/1.1 200 OK`r`nContent-Type: $ct`r`nContent-Length: $($bytes.Length)`r`nConnection: close`r`n`r`n\";" ^
  "        $hBytes = [System.Text.Encoding]::ASCII.GetBytes($header);" ^
  "        $ssl.Write($hBytes, 0, $hBytes.Length);" ^
  "        $ssl.Write($bytes, 0, $bytes.Length);" ^
  "      } else {" ^
  "        $body = [System.Text.Encoding]::UTF8.GetBytes('Not found');" ^
  "        $header = \"HTTP/1.1 404 Not Found`r`nContent-Type: text/plain; charset=utf-8`r`nContent-Length: $($body.Length)`r`nConnection: close`r`n`r`n\";" ^
  "        $hBytes = [System.Text.Encoding]::ASCII.GetBytes($header);" ^
  "        $ssl.Write($hBytes, 0, $hBytes.Length);" ^
  "        $ssl.Write($body, 0, $body.Length);" ^
  "      }" ^
  "      $ssl.Flush();" ^
  "    }" ^
  "  } catch {" ^
  "    Write-Host ('Connection error: ' + $_.Exception.Message) -ForegroundColor Red;" ^
  "  } finally {" ^
  "    if ($ssl -ne $null) { $ssl.Dispose() }" ^
  "    if ($client -ne $null) { $client.Close() }" ^
  "  }" ^
  "}"

pause