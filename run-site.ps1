param(
    [ValidateRange(1, 65535)]
    [int]$Port = 8081,
    [switch]$NoBrowser
)

$ErrorActionPreference = 'Stop'
$siteUrl = "http://localhost:$Port/"
$siteRoot = (Resolve-Path $PSScriptRoot).Path
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add($siteUrl)

try {
    $listener.Start()
} catch {
    Write-Host "Could not start Sido on port $Port. Try run-site.bat -Port 8082." -ForegroundColor Red
    Write-Host $_.Exception.Message
    exit 1
}

Write-Host "Serving Sido at $siteUrl" -ForegroundColor Green
Write-Host 'Keep this window open. Press Ctrl+C to stop the server.'
if (-not $NoBrowser) {
    try { Start-Process $siteUrl }
    catch { Write-Warning "Open $siteUrl in your browser." }
}

$rootPrefix = $siteRoot.TrimEnd('\') + '\'

$types = @{
    '.zip' = 'application/zip'
    '.lua' = 'text/plain; charset=utf-8'
    '.html' = 'text/html; charset=utf-8'
    '.css' = 'text/css; charset=utf-8'
    '.js' = 'application/javascript; charset=utf-8'
    '.txt' = 'text/plain; charset=utf-8'
    '.json' = 'application/json; charset=utf-8'
    '.svg' = 'image/svg+xml'
    '.png' = 'image/png'
    '.jpg' = 'image/jpeg'
    '.jpeg' = 'image/jpeg'
    '.gif' = 'image/gif'
    '.webp' = 'image/webp'
    '.ico' = 'image/x-icon'
    '.mp4' = 'video/mp4'
    '.mp3' = 'audio/mpeg'
    '.woff' = 'font/woff'
    '.woff2' = 'font/woff2'
    '.ttf' = 'font/ttf'
    '.otf' = 'font/otf'
}

try {
    while ($listener.IsListening) {
        $pending = $listener.GetContextAsync()
        while (-not $pending.IsCompleted) { Start-Sleep -Milliseconds 20 }
        $context = $pending.GetAwaiter().GetResult()
        $context.Response.AddHeader('Cache-Control', 'no-store')
        $relative = [Uri]::UnescapeDataString($context.Request.Url.AbsolutePath.TrimStart('/'))

        if ([string]::IsNullOrWhiteSpace($relative)) {
            $relative = 'index.html'
        }

        try {
            $filePath = [IO.Path]::GetFullPath([IO.Path]::Combine($siteRoot, $relative))
        } catch {
            $context.Response.StatusCode = 400
            $context.Response.Close()
            continue
        }

        if (-not $filePath.StartsWith($rootPrefix, [StringComparison]::OrdinalIgnoreCase)) {
            $context.Response.StatusCode = 403
            $context.Response.Close()
            continue
        }

        if (Test-Path -LiteralPath $filePath -PathType Container) {
            if (-not $context.Request.Url.AbsolutePath.EndsWith('/')) {
                $context.Response.Redirect($siteUrl + $context.Request.Url.AbsolutePath.TrimStart('/') + '/' + $context.Request.Url.Query)
                $context.Response.Close()
                continue
            }
            $filePath = Join-Path $filePath 'index.html'
        }

        $status = 200
        if (-not (Test-Path -LiteralPath $filePath -PathType Leaf)) {
            $status = 404
            $filePath = Join-Path $siteRoot '404.html'
        }

        $extension = [IO.Path]::GetExtension($filePath).ToLowerInvariant()

        if ($types.ContainsKey($extension)) {
            $context.Response.ContentType = $types[$extension]
        }

        else {
            $context.Response.ContentType = 'application/octet-stream'
        }

        $file = $null
        try {
            $file = [IO.File]::OpenRead($filePath)
            $length = $file.Length
            $start = [long]0
            $end = $length - 1
            $context.Response.AddHeader('Accept-Ranges', 'bytes')
            $context.Response.StatusCode = $status
            $range = $context.Request.Headers['Range']
            if ($status -eq 200 -and $range) {
                $valid = $false
                if ($length -gt 0 -and $range -match '^bytes=(\d*)-(\d*)$') {
                    $first = $Matches[1]
                    $last = $Matches[2]
                    $number = [long]0
                    $lastNumber = [long]0
                    if ($first -eq '' -and [long]::TryParse($last, [ref]$lastNumber) -and $lastNumber -gt 0) {
                        $start = [Math]::Max([long]0, $length - $lastNumber)
                        $valid = $true
                    } elseif ([long]::TryParse($first, [ref]$number) -and $number -lt $length) {
                        $start = $number
                        if ($last -eq '') {
                            $valid = $true
                        } elseif ([long]::TryParse($last, [ref]$lastNumber) -and $lastNumber -ge $start) {
                            $end = [Math]::Min($end, $lastNumber)
                            $valid = $true
                        }
                    }
                }
                if (-not $valid) {
                    $context.Response.StatusCode = 416
                    $context.Response.AddHeader('Content-Range', "bytes */$length")
                    $context.Response.ContentLength64 = 0
                    continue
                }
                $context.Response.StatusCode = 206
                $context.Response.AddHeader('Content-Range', "bytes $start-$end/$length")
            }
            $remaining = $end - $start + 1
            $context.Response.ContentLength64 = $remaining
            if ($context.Request.HttpMethod -ne 'HEAD') {
                $file.Position = $start
                $buffer = New-Object byte[] 65536
                while ($remaining -gt 0) {
                    $count = $file.Read($buffer, 0, [int][Math]::Min($remaining, $buffer.Length))
                    if ($count -eq 0) { break }
                    $context.Response.OutputStream.Write($buffer, 0, $count)
                    $remaining -= $count
                }
            }
        } catch [System.IO.IOException] {
            # A browser can cancel a video request while switching or seeking.
        } catch [System.Net.HttpListenerException] {
            # A disconnected client must not stop the local preview server.
        } finally {
            if ($null -ne $file) { $file.Dispose() }
            $context.Response.Close()
        }
    }
} finally {
    $listener.Stop()
    $listener.Close()
}