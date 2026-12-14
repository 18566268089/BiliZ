function ConvertTo-BuildProxy {
    param([string]$Value)
    if ([string]::IsNullOrWhiteSpace($Value)) { return $null }
    $address = $Value.Trim()
    if (-not $address.Contains('://')) { $address = 'http://' + $address }
    $uri = $null
    if (-not [uri]::TryCreate($address, [UriKind]::Absolute, [ref]$uri) -or
        $uri.Scheme -ne 'http' -or -not $uri.Host -or $uri.UserInfo -or
        $uri.AbsolutePath -ne '/' -or $uri.Query -or $uri.Fragment) {
        throw 'Build proxy must be an HTTP/Mixed proxy URL without credentials, path or query.'
    }
    return $uri
}

function ConvertFrom-WindowsBuildProxy {
    param([bool]$Enabled, [string]$Server)
    if (-not $Enabled -or -not $Server) { return $null }
    if (-not $Server.Contains('=')) { return ConvertTo-BuildProxy $Server }
    $entries = @{}
    foreach ($part in $Server.Split(';')) {
        $pair = $part.Split('=', 2)
        if ($pair.Count -eq 2) { $entries[$pair[0].Trim()] = $pair[1].Trim() }
    }
    if ($entries['https']) { return ConvertTo-BuildProxy $entries['https'] }
    if ($entries['http']) { return ConvertTo-BuildProxy $entries['http'] }
    return $null
}

function Enable-BuildNetwork {
    $proxy = $null
    if ($env:BILIVIDEO_PROXY -eq 'direct') {
        Write-Host 'Build network: direct (explicitly selected)'
        return
    }
    if ($env:BILIVIDEO_PROXY) { $proxy = ConvertTo-BuildProxy $env:BILIVIDEO_PROXY }
    else {
        $candidate = @($env:HTTPS_PROXY, $env:HTTP_PROXY) | Where-Object { $_ } | Select-Object -First 1
        if ($candidate) { $proxy = ConvertTo-BuildProxy $candidate }
        else {
            $settings = Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction SilentlyContinue
            if ($settings) { $proxy = ConvertFrom-WindowsBuildProxy ($settings.ProxyEnable -eq 1) $settings.ProxyServer }
        }
    }
    if (-not $proxy) { Write-Host 'Build network: direct (no enabled HTTP proxy detected)'; return }
    $proxyHost = $proxy.DnsSafeHost
    $proxyPort = $proxy.Port
    $javaProxy = "-Dhttp.proxyHost=$proxyHost -Dhttp.proxyPort=$proxyPort -Dhttps.proxyHost=$proxyHost -Dhttps.proxyPort=$proxyPort -Dhttp.nonProxyHosts=localhost|127.*|[::1]"
    $env:JAVA_TOOL_OPTIONS = (@($env:JAVA_TOOL_OPTIONS, $javaProxy) | Where-Object { $_ }) -join ' '
    $env:HTTP_PROXY = $proxy.AbsoluteUri.TrimEnd('/')
    $env:HTTPS_PROXY = $env:HTTP_PROXY
    $env:NO_PROXY = (@($env:NO_PROXY, 'localhost,127.0.0.1,::1') | Where-Object { $_ }) -join ','
    Write-Host "Build network: HTTP proxy $proxyHost`:$proxyPort (current process only)"
}
