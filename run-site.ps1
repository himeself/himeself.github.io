$siteRoot = (Resolve-Path $PSScriptRoot).Path
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add('http://localhost:8081/')

try {
    $listener.Start()
} catch {
    Write-Host 'Could not start the local site server. Port 8081 may already be in use.' -ForegroundColor Red
    Write-Host $_.Exception.Message
    exit 1
}

Write-Host 'Serving the site at http://localhost:8081/' -ForegroundColor Green
Write-Host 'Keep this window open. Press Ctrl+C to stop the server.'
Start-Process 'http://localhost:8081/'

$rootPrefix = $siteRoot.TrimEnd('\') + '\'

$types = @{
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
        $context = $listener.GetContext()
        $relative = [Uri]::UnescapeDataString($context.Request.Url.AbsolutePath.TrimStart('/'))

        if ([string]::IsNullOrWhiteSpace($relative)) {
            $relative = 'index.html'
        }

        $candidate = Join-Path $siteRoot ($relative -replace '/', '\')
        $filePath = [IO.Path]::GetFullPath($candidate)

        if (-not $filePath.StartsWith($rootPrefix, [StringComparison]::OrdinalIgnoreCase)) {
            $context.Response.StatusCode = 403
            $context.Response.Close()
            continue
        }

        if (Test-Path -LiteralPath $filePath -PathType Container) {
            $filePath = Join-Path $filePath 'index.html'
        }

        if (-not (Test-Path -LiteralPath $filePath -PathType Leaf)) {
            $context.Response.StatusCode = 404
            $context.Response.Close()
            continue
        }

        $extension = [IO.Path]::GetExtension($filePath).ToLowerInvariant()

        if ($types.ContainsKey($extension)) {
            $context.Response.ContentType = $types[$extension]
        }

        $file = $null
        try {
            $file = [IO.File]::OpenRead($filePath)
            $length = $file.Length
            $start = [long]0
            $end = $length - 1
            $context.Response.AddHeader('Accept-Ranges', 'bytes')
            $context.Response.StatusCode = 200
            $range = $context.Request.Headers['Range']
            if ($range) {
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