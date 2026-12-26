<#
.SYNOPSIS
    The edge's own behaviour on the running release: whose address it takes for the client's, the client's network its
    limits count, what every answer tells a browser, and what a process says to its own network alone.
.DESCRIPTION
    Run from the repository's root once the release is up (`docker compose up`; the edge and the player app are enough). A
    request "from the tunnel" comes from a throwaway container of the edge's own image at the tunnel connector's fixed
    address on the edge network, naming a client in CF-Connecting-IP; a request from any other address names one too, and
    must not be believed. The edge's access log says which address and network it took. Exits 0 when every check holds, 1
    naming each that does not.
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
# The identity provider's host routes named paths alone, so any other is answered by the edge itself: a 404.
$edgesOwn = 'auth.localhost'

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

# The access log writes a 404 too: by a path of its own each case's line is found.
for ($i = 0; $i -lt $cases.Count; $i++) { $cases[$i].Path = "/edge-check-$run-$i" }

# One throwaway container an address, for all the requests that come from it.
foreach ($sender in $cases | Group-Object { $_.From }) {
    $requests = foreach ($case in $sender.Group) {
        "wget -q -O /dev/null --header 'Host: $edgesOwn' --header 'CF-Connecting-IP: $($case.Names)' http://nginx$($case.Path)"
    }
    docker run --rm --network $network --ip $sender.Name --entrypoint sh $edgeImage -c ($requests -join '; ') 2>&1 | Out-Null
}

$log = docker compose logs nginx --no-log-prefix 2>&1
foreach ($case in $cases) {
    $line = $log | Where-Object { $_ -match " $($case.Path) " } | Select-Object -First 1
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

function Get-Answer([string] $hostName, [string] $path) {
    # By the address the edge publishes on: a name would be tried over IPv6 first.
    Invoke-WebRequest -Uri "http://127.0.0.1$path" -Headers @{ Host = $hostName } -SkipHttpErrorCheck -UseBasicParsing
}

# What every answer tells a browser, the edge's own and a page it passes on alike: each header once, but the policy - a
# page's own stands beside the edge's, and a browser keeps to both.
$policy = 'Content-Security-Policy'
$expected = [ordered]@{
    'X-Robots-Tag'              = 'noindex, nofollow, noarchive, nosnippet'
    'Strict-Transport-Security' = 'max-age=31536000'
    $policy                     = "frame-ancestors 'none'"
    'X-Content-Type-Options'    = 'nosniff'
    'Referrer-Policy'           = 'same-origin'
}
$answers = [ordered]@{
    "the edge's own answer" = @{ Host = $edgesOwn; Path = "/edge-check-$run"; Status = 404 }
    "the player app's page" = @{ Host = 'localhost'; Path = '/'; Status = 200 }
}
foreach ($name in $answers.Keys) {
    $asked = $answers[$name]
    $answer = Get-Answer $asked.Host $asked.Path
    if ($answer.StatusCode -ne $asked.Status) { $problems.Add("${name}: $($answer.StatusCode), not $($asked.Status)") }
    foreach ($header in $expected.Keys) {
        $values = @($answer.Headers[$header])
        $right = @($values | Where-Object { $_ -eq $expected[$header] })
        if ($right.Count -ne 1 -or ($values.Count -ne 1 -and $header -ne $policy)) {
            $problems.Add("${name}: the header $header is '$($values -join ' | ')', not '$($expected[$header])' once")
        }
    }
}

# What a process tells its own network alone: that it runs, that it is ready, which build it is. The player app gets every
# path the edge gives to no one else, so these are kept inside by name.
$inside = '/health', '/ready', '/version'
foreach ($path in $inside) {
    $told = docker compose exec -T nginx wget -q -O - "http://user-web-app:8080$path" 2>&1
    if ($LASTEXITCODE -ne 0) { $problems.Add("inside, the player app does not answer ${path}: $told") }
    $outside = (Get-Answer 'localhost' $path).StatusCode
    if ($outside -ne 404) { $problems.Add("$path of the player app is answered outside: $outside") }
}

if ($problems.Count -gt 0) {
    $problems | ForEach-Object { Write-Host "FAIL  $_" }
    throw "The edge: $($problems.Count) check(s) failed."
}
Write-Host ("The edge: $($cases.Count) client addresses, $($expected.Count) headers on $($answers.Count) answers, " +
    "$($inside.Count) paths kept inside - all as they should be.")
