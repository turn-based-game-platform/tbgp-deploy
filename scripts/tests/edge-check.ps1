<#
.SYNOPSIS
    The edge's own behaviour on the running release: whose address it takes for the client's, the client's network its
    limits count, and what every answer tells a browser.
.DESCRIPTION
    Run from the repository's root once the release is up (`docker compose up`; the edge alone is enough). A request
    "from the tunnel" comes from a throwaway container of the edge's own image at the tunnel connector's fixed address on
    the edge network, naming a client in CF-Connecting-IP; a request from any other address names one too, and must not
    be believed. The edge's access log says which address and network it took. Exits 0 when every check holds, 1 naming
    each that does not.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

# compose.yaml: the edge network of the project `tbgp`, the tunnel connector's address on it.
$network = 'tbgp_edge'
$tunnel = '10.89.1.20'
$stranger = '10.89.1.21'
$run = Get-Random -Minimum 100000 -Maximum 999999
$edgeImage = (docker compose config --format json | ConvertFrom-Json).services.nginx.image

# Each case: where the request comes from, the client it names, the address and the network the edge must take. nginx
# writes an IPv6 address in its short form - a long one named is read back short.
$cases = @(
    @{ From = $tunnel;   Names = '203.0.113.7';             Address = '203.0.113.7';           Network = '203.0.113.7' }
    @{ From = $tunnel;   Names = '2001:db8:1:2:3:4:5:6';    Address = '2001:db8:1:2:3:4:5:6';  Network = '2001:db8:1:2' }
    @{ From = $tunnel;   Names = '2001:db8:1:2::5';         Address = '2001:db8:1:2::5';       Network = '2001:db8:1:2' }
    @{ From = $tunnel;   Names = '2001:db8:1::5';           Address = '2001:db8:1::5';         Network = '2001:db8:1:0' }
    @{ From = $tunnel;   Names = '2001:DB8:0:0:1:0:0:1';    Address = '2001:db8::1:0:0:1';     Network = '2001:db8:0:0' }
    @{ From = $tunnel;   Names = '2001::a:b:c:d:e';         Address = '2001::a:b:c:d:e';       Network = '2001:0:0:a' }
    @{ From = $tunnel;   Names = '2001::a';                 Address = '2001::a';               Network = '2001:0:0:0' }
    @{ From = $tunnel;   Names = '::a:b:c:d:e:f';           Address = '::a:b:c:d:e:f';         Network = '0:0:a:b' }
    @{ From = $tunnel;   Names = '::a:b:c:d:e';             Address = '::a:b:c:d:e';           Network = '0:0:0:a' }
    @{ From = $tunnel;   Names = '::1';                     Address = '::1';                   Network = '0:0:0:0' }
    @{ From = $stranger; Names = '203.0.113.9';             Address = $stranger;               Network = $stranger }
)

$problems = [System.Collections.Generic.List[string]]::new()

for ($i = 0; $i -lt $cases.Count; $i++) {
    $case = $cases[$i]
    # A path no host routes: a 404, which the access log still writes - by this path the line is found.
    $path = "/edge-check-$run-$i"
    docker run --rm --network $network --ip $case.From --entrypoint wget $edgeImage `
        -q -O /dev/null --header 'Host: localhost' --header "CF-Connecting-IP: $($case.Names)" "http://nginx$path" 2>&1 |
        Out-Null
}

$log = docker compose logs nginx --no-log-prefix 2>&1
for ($i = 0; $i -lt $cases.Count; $i++) {
    $case = $cases[$i]
    $line = $log | Where-Object { $_ -match " /edge-check-$run-$i " } | Select-Object -First 1
    if (-not $line) {
        $problems.Add("from $($case.From) naming $($case.Names): no line in the edge's log")
        continue
    }
    if ($line -notmatch '^(\S+) net=(\S+) ') {
        $problems.Add("from $($case.From) naming $($case.Names): a line not of the edge's form - $line")
        continue
    }
    if ($Matches[1] -ne $case.Address -or $Matches[2] -ne $case.Network) {
        $problems.Add("from $($case.From) naming $($case.Names): took $($Matches[1]) of network $($Matches[2]), " +
            "not $($case.Address) of $($case.Network)")
    }
}

# What every answer tells a browser - a 404 too.
$answer = Invoke-WebRequest -Uri "http://localhost/edge-check-$run" -SkipHttpErrorCheck -UseBasicParsing
$expected = [ordered]@{
    'X-Robots-Tag'              = 'noindex, nofollow, noarchive, nosnippet'
    'Strict-Transport-Security' = 'max-age=31536000'
    'Content-Security-Policy'   = "frame-ancestors 'none'"
    'X-Content-Type-Options'    = 'nosniff'
    'Referrer-Policy'           = 'same-origin'
}
foreach ($name in $expected.Keys) {
    $values = @($answer.Headers[$name])
    if ($values.Count -ne 1 -or $values[0] -ne $expected[$name]) {
        $problems.Add("the header $name is '$($values -join ' | ')', not '$($expected[$name])' once")
    }
}

if ($problems.Count -gt 0) {
    $problems | ForEach-Object { Write-Host "FAIL  $_" }
    throw "The edge: $($problems.Count) check(s) failed."
}
Write-Host "The edge: $($cases.Count) client addresses and $($expected.Count) headers - all as they should be."
