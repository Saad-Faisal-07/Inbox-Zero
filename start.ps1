# Simple Inbox Zero Starter Script
$port = 8000
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$port/")

Write-Host "Starting Inbox Zero Server on port $port..." -ForegroundColor Cyan

try {
    $listener.Start()
    Write-Host "Success! The server is up and listening." -ForegroundColor Green
    Write-Host "Open your browser to: http://localhost:$port" -ForegroundColor Green
    Write-Host "Press Ctrl+C to shutdown the server." -ForegroundColor Yellow
    
    while ($listener.IsListening) {
        $context = $listener.GetContext()
        $request = $context.Request
        $response = $context.Response
        
        $urlPath = $request.Url.LocalPath
        if ($urlPath -eq "/") { $urlPath = "index.html" }
        $urlPath = $urlPath.TrimStart("/").Replace("/", "\")
        $filePath = Join-Path $PSScriptRoot $urlPath
        
        if (Test-Path $filePath -PathType Leaf) {
            $bytes = [System.IO.File]::ReadAllBytes($filePath)
            $ext = [System.IO.Path]::GetExtension($filePath).ToLower()
            switch ($ext) {
                ".html" { $response.ContentType = "text/html; charset=utf-8" }
                ".js"   { $response.ContentType = "application/javascript; charset=utf-8" }
                ".css"  { $response.ContentType = "text/css; charset=utf-8" }
                ".json" { $response.ContentType = "application/json; charset=utf-8" }
                default { $response.ContentType = "application/octet-stream" }
            }
            $response.ContentLength64 = $bytes.Length
            $response.OutputStream.Write($bytes, 0, $bytes.Length)
        } else {
            $response.StatusCode = 404
            $errBytes = [System.Text.Encoding]::UTF8.GetBytes("File Not Found")
            $response.ContentType = "text/plain"
            $response.ContentLength64 = $errBytes.Length
            $response.OutputStream.Write($errBytes, 0, $errBytes.Length)
        }
        $response.OutputStream.Close()
    }
} catch {
    Write-Host "Error: Could not run server on http://localhost:$port" -ForegroundColor Red
    if ($_.Exception.Message -match "denied" -or $_.Exception.Message -match "permission") {
        Write-Host "Permission Denied: Try running PowerShell as Administrator." -ForegroundColor Yellow
    } elseif ($_.Exception.Message -match "already in use" -or $_.Exception.Message -match "permitted") {
        Write-Host "Port Conflict: Port $port is already in use by another process. Please close any other servers." -ForegroundColor Yellow
    } else {
        Write-Host "Details: $($_.Exception.Message)" -ForegroundColor Red
    }
} finally {
    $listener.Close()
}
