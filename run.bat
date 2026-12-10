@echo off
chcp 65001 >nul
cd /d "%~dp0"

set "PORT=%~1"
if "%PORT%"=="" set "PORT=3443"

set "BUILD_DIR=Export\html5\bin"
set "CERT_DIR=%~dp0.cert"
set "PFX_PATH=%CERT_DIR%\localhost.pfx"

echo [1/4] Freeing port %PORT%...
for /f "tokens=5" %%a in ('netstat -aon ^| findstr ":%PORT% " ^| findstr "LISTENING"') do (
  taskkill /F /PID %%a >nul 2>&1
)

echo [2/4] Cleaning and building HTML5 (auto-detect)...
if exist "Export\html5" rmdir /s /q "Export\html5"
lime build html5 -clean -debug -DISF_VERBOSE_LOG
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