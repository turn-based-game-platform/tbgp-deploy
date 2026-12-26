<#
.SYNOPSIS
  A rehearsal of pin-images.ps1 on made-up releases: gh is a stand-in answering the tags and their messages a case gives,
  the compose file and the release check's workflow are copies of this repository's. Nothing is asked of GitHub and
  nothing here is written. Run after any change of the script:
    pwsh -NoProfile -File scripts/tests/pin-images-rehearsal.ps1
#>
$ErrorActionPreference = 'Stop'

$script = Join-Path $PSScriptRoot '..\pin-images.ps1'
$root = Join-Path $PSScriptRoot '..\..'
$work = Join-Path ([IO.Path]::GetTempPath()) "pin-images-rehearsal-$PID"
$compose = Join-Path $work 'compose.yaml'
$workflow = Join-Path $work 'release-check.yml'
$registry = 'ghcr.io/turn-based-game-platform'
$e2eCommit = '1' * 40

# Each repository's images, as its main pipeline names them in its release tag: a service's its own, the Identity Service's
# the email stub too, the web apps' the player's.
$released = [ordered]@{
    'tbgp-identity-service'     = @('tbgp-identity-service', 'tbgp-resend-stub')
    'tbgp-chat-service'         = @('tbgp-chat-service')
    'tbgp-game-service'         = @('tbgp-game-service')
    'tbgp-notification-service' = @('tbgp-notification-service')
    'tbgp-user-bff'             = @('tbgp-user-bff')
    'tbgp-admin-bff'            = @('tbgp-admin-bff')
    'tbgp-frontend'             = @('tbgp-user-web-app')
}

function Digest([string] $image) {
    'sha256:' + [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($image))).ToLowerInvariant()
}

# gh, as pin-images.ps1 asks it (its --jq applied already): a repository's tags, a tag's message, the host's commit.
# $global:case says what each repository released: its tag's kind and the images its message names.
function global:gh {
    $line = $args -join ' '
    $global:LASTEXITCODE = 0
    if ($line -match 'repos/[^/]+/([^/]+)/git/matching-refs/tags/v') {
        $repo = $Matches[1]
        "refs/tags/v9.9.9`t$($global:case[$repo].Kind)`tsha-$repo"
    }
    elseif ($line -match 'repos/[^/]+/[^/]+/git/tags/sha-(\S+)') {
        "Release v9.9.9"
        ""
        foreach ($image in $global:case[$Matches[1]].Images) { "image $registry/$image@$(Digest $image)" }
    }
    elseif ($line -match 'tbgp-platform-host/commits/') { $e2eCommit }
    else { throw "the stand-in gh was asked what it does not know: $line" }
}

function Case([hashtable] $changes = @{}) {
    $global:case = @{}
    foreach ($repo in $released.Keys) { $global:case[$repo] = @{ Kind = 'tag'; Images = $released[$repo] } }
    foreach ($repo in $changes.Keys) { $global:case[$repo] = $changes[$repo] }
    Copy-Item (Join-Path $root 'compose.yaml') $compose -Force
    Copy-Item (Join-Path $root '.github\workflows\release-check.yml') $workflow -Force
}

function Pin([hashtable] $more = @{}) {
    & $script -ComposeFile $compose -WorkflowFile $workflow @more *> $null
}

$fail = 0
function Check([string] $what, [scriptblock] $holds) {
    $ok = try { & $holds } catch { $false }
    if ($ok) { Write-Host "PASS  $what" } else { Write-Host "FAIL  $what"; $script:fail = 1 }
}
function Refused([string] $words, [hashtable] $more = @{}) {
    $before = Get-Content $compose -Raw
    try { Pin $more; return $false }
    catch { return $_.Exception.Message -like "*$words*" -and (Get-Content $compose -Raw) -eq $before }
}

New-Item -ItemType Directory $work -Force | Out-Null
try {
    Case
    Pin
    Check 'every image of every release pinned at its release and digest, the E2E suite at its commit' {
        $text = Get-Content $compose -Raw
        $all = foreach ($repo in $released.Keys) { foreach ($image in $released[$repo]) { "image: $registry/${image}:9.9.9@$(Digest $image)" } }
        @($all | Where-Object { -not $text.Contains($_) }).Count -eq 0 -and
            (Get-Content $workflow -Raw).Contains("E2E_REVISION: $e2eCommit")
    }

    Case
    Pin @{ WhatIf = $true }
    Check 'with -WhatIf nothing is written' { (Get-Content $compose -Raw) -eq (Get-Content (Join-Path $root 'compose.yaml') -Raw) }

    Case @{ 'tbgp-chat-service' = @{ Kind = 'commit'; Images = @() } }
    Check 'a lightweight tag is refused, nothing written' { Refused 'lightweight tag' }

    Case @{ 'tbgp-game-service' = @{ Kind = 'tag'; Images = @() } }
    Check 'a tag naming no image is refused, nothing written' { Refused 'names no image' }

    # The email stub's line is pinned already, by an earlier release: a tag of the Identity Service that names only the
    # service's image would leave the stub at that earlier digest, beside a newer service.
    Case @{ 'tbgp-identity-service' = @{ Kind = 'tag'; Images = @('tbgp-identity-service') } }
    Check 'an incomplete tag is refused - an image pinned before and named by no release now, nothing written' {
        Refused 'tbgp-resend-stub'
    }

    Case
    Check 'a release of a repository with no image here is refused' { Refused 'no image of the platform' @{ Release = @{ 'tbgp-other' = '1.0.0' } } }
}
finally {
    Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item function:global:gh -ErrorAction SilentlyContinue
    Remove-Variable case -Scope Global -ErrorAction SilentlyContinue
}

if ($fail) { throw 'the rehearsal failed' }
Write-Host 'All passed.'
