# Run before the separate test-tone sender. No playback or audio files.
param([ValidateRange(1,65535)][int]$Port = 5001)
$ErrorActionPreference = 'Stop'
$receiver = [System.Net.Sockets.UdpClient]::new()
try {
    $receiver.Client.ReceiveBufferSize = 262144
    $receiver.Client.Bind([System.Net.IPEndPoint]::new([System.Net.IPAddress]::Any, $Port))
    $peer = [System.Net.IPEndPoint]::new([System.Net.IPAddress]::Any, 0)
    Write-Host "Waiting up to 60 seconds on UDP $Port"
    $receiver.Client.ReceiveTimeout = 60000
    $first = $receiver.Receive([ref]$peer)
    $timer = [System.Diagnostics.Stopwatch]::StartNew()
    $source = $peer
    $receiver.Client.ReceiveTimeout = 3000
    $count = 1
    $previous = 0.0
    $maximum = 0.0
    $over30 = 0
    $over100 = 0
    $unexpected = [int]($first.Length -ne 1024)
    while ($timer.Elapsed.TotalSeconds -lt 120) {
        try {
            $packet = $receiver.Receive([ref]$peer)
        } catch {
            $cause = $_.Exception.GetBaseException()
            if ($cause.SocketErrorCode -eq [System.Net.Sockets.SocketError]::TimedOut -or
                $cause.SocketErrorCode -eq [System.Net.Sockets.SocketError]::WouldBlock) { break }
            throw
        }
        $now = $timer.Elapsed.TotalMilliseconds
        if (-not $source.Equals($peer)) { continue }
        $gap = $now - $previous
        $previous = $now
        $maximum = [Math]::Max($maximum, $gap)
        if ($gap -gt 30) { $over30++ }
        if ($gap -gt 100) { $over100++ }
        if ($packet.Length -ne 1024) { $unexpected++ }
        $count++
    }
    'received={0} unexpected_size={1} max_gap_ms={2:F1} gaps_over_30ms={3} gaps_over_100ms={4}' -f $count,$unexpected,$maximum,$over30,$over100
} finally {
    $receiver.Dispose()
}
