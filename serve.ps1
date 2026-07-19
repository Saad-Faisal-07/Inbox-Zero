# Lightweight PowerShell Static File Web Server
$port = 8000
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$port/")

try {
    $listener.Start()
    Write-Host "=============================================" -ForegroundColor Green
    Write-Host "  Inbox Zero Web Server successfully started!" -ForegroundColor Green
    Write-Host "  Running at: http://localhost:$port/" -ForegroundColor Green
    Write-Host "  Press Ctrl+C in this terminal to stop." -ForegroundColor Yellow
    Write-Host "=============================================" -ForegroundColor Green
    
    while ($listener.IsListening) {
        $context = $listener.GetContext()
        $request = $context.Request
        $response = $context.Response
        
        # Translate requested URL path to local file path
        $urlPath = $request.Url.LocalPath
        if ($urlPath -eq "/") {
            $urlPath = "index.html"
        }
        
        # Clean URL path to prevent directory traversal and remove leading slash to fix Join-Path root bug
        $urlPath = $urlPath.TrimStart("/").Replace("/", "\")
        $filePath = Join-Path $PSScriptRoot $urlPath
        
        if (Test-Path $filePath -PathType Leaf) {
            $bytes = [System.IO.File]::ReadAllBytes($filePath)
            
            # Match MIME types
            $ext = [System.IO.Path]::GetExtension($filePath).ToLower()
            switch ($ext) {
                ".html" { $response.ContentType = "text/html; charset=utf-8" }
                ".js"   { $response.ContentType = "application/javascript; charset=utf-8" }
                ".css"  { $response.ContentType = "text/css; charset=utf-8" }
                ".json" { $response.ContentType = "application/json; charset=utf-8" }
                ".png"  { $response.ContentType = "image/png" }
                ".jpg"  { $response.ContentType = "image/jpeg" }
                ".ico"  { $response.ContentType = "image/x-icon" }
                default { $response.ContentType = "application/octet-stream" }
            }
            
            $response.ContentLength64 = $bytes.Length
            $response.OutputStream.Write($bytes, 0, $bytes.Length)
        } else {
            $response.StatusCode = 404
            $errBytes = [System.Text.Encoding]::UTF8.GetBytes("404 Not Found")
            $response.ContentType = "text/plain"
            $response.ContentLength64 = $errBytes.Length
            $response.OutputStream.Write($errBytes, 0, $errBytes.Length)
        }
        $response.OutputStream.Close()
    }
} catch {
    Write-Host "=============================================" -ForegroundColor Red
    Write-Host "  ERROR: Could not start the web server." -ForegroundColor Red
    if ($_.Exception.Message -like "*already in use*" -or $_.Exception.InnerException.Message -like "*already in use*" -or $_.Exception.Message -like "*permitted*") {
        Write-Host "  Port $port is already in use by another process!" -ForegroundColor Yellow
        Write-Host "  Please stop any other running servers on port $port." -ForegroundColor Yellow
    } else {
        Write-Host "  $($_.Exception.Message)" -ForegroundColor Red
    }
    Write-Host "=============================================" -ForegroundColor Red
} finally {
    $listener.Close()
}
