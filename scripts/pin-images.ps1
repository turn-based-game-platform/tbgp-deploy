#requires -Version 5.1
<#
.SYNOPSIS
  Pins what the release runs and what checks it: the services' and the web app's images in compose.yaml, each by the
  digest its release reported, and the commit of the platform host's E2E suite in the release check's workflow.

.DESCRIPTION
  A main pipeline releases its repository under the annotated tag vX.Y.Z on the merge commit, and the tag's message names
  every image it pushed, one line each: "image <name>@sha256:<digest>" (the Identity Service's names the email
  provider's stub too). For each repository this script reads that message from its newest release - or from the release
  -Release names - and writes each image it names into compose.yaml as <name>:<version>@<digest>: the digest as the
  release reported it, never looked up by tag in the registry, where a tag can be moved. Every image of the platform's
  own must be pinned by a release it reads now - one pinned before and named by none now would stay at its earlier
  digest - or nothing is written. Its rehearsal: tests/pin-images-rehearsal.ps1.
  The E2E suite is pinned the same way, by a commit, never a branch or a tag: the newest commit of the platform host's
  main branch - or the one -E2ERevision names - written in full as E2E_REVISION of the release check's workflow.
  It changes only those lines; review the diff and commit it - it reaches main by a pull request, whose release check
  runs on it.
  Needs gh, logged in with access to those repositories and the platform host's.

.PARAMETER Release
  The release to pin for a repository instead of its newest, e.g. @{ 'tbgp-chat-service' = '0.4.0' }.

.PARAMETER E2ERevision
  The platform host's commit (a hash, or a ref the host resolves) to pin instead of its main branch's newest.

.PARAMETER ComposeFile
  The compose file to change: this repository's compose.yaml by default.

.PARAMETER WorkflowFile
  The release check's workflow to change: this repository's .github/workflows/release-check.yml by default.

.EXAMPLE
  .\scripts\pin-images.ps1 -WhatIf
  Shows what it would pin and changes nothing.

.EXAMPLE
  .\scripts\pin-images.ps1
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [hashtable] $Release = @{},
    [string] $E2ERevision = 'main',
    [string] $ComposeFile = (Join-Path $PSScriptRoot '..\compose.yaml'),
    [string] $WorkflowFile = (Join-Path $PSScriptRoot '..\.github\workflows\release-check.yml')
)

$ErrorActionPreference = 'Stop'

$org = 'turn-based-game-platform'
$repositories = @(
    'tbgp-identity-service',
    'tbgp-chat-service',
    'tbgp-game-service',
    'tbgp-notification-service',
    'tbgp-user-bff',
    'tbgp-admin-bff',
    'tbgp-frontend'
)

function Invoke-Gh {
    # A native command's failure does not stop a script by itself: its exit code is checked here.
    $output = & gh @args
    if ($LASTEXITCODE -ne 0) { throw "gh $($args -join ' ') failed with exit code $LASTEXITCODE" }
    $output
}

function Get-ReleaseImages([string] $repo, [string] $wanted) {
    # Every tag v<major>.<minor>.<patch> of the repository: its version, the kind of object it names and that object.
    $tags = @(Invoke-Gh api --paginate "repos/$org/$repo/git/matching-refs/tags/v" --jq '.[] | [.ref, .object.type, .object.sha] | @tsv' |
        ForEach-Object {
            $ref, $type, $sha = $_ -split "`t"
            if ($ref -match '^refs/tags/v(\d+\.\d+\.\d+)$') {
                [pscustomobject]@{ Version = [version]$Matches[1]; Type = $type; Sha = $sha }
            }
        })
    if ($wanted) {
        $tag = $tags | Where-Object { $_.Version -eq [version]$wanted }
        if (-not $tag) { throw "$repo has no tag v$wanted" }
    }
    else {
        $tag = $tags | Sort-Object Version -Descending | Select-Object -First 1
        if (-not $tag) { throw "$repo has no release tag" }
    }
    if ($tag.Type -ne 'tag') {
        throw "v$($tag.Version) of $repo is a lightweight tag: no main pipeline released it, and no message names its images"
    }

    $message = Invoke-Gh api "repos/$org/$repo/git/tags/$($tag.Sha)" --jq '.message'
    $images = @($message | ForEach-Object {
            if ($_.Trim() -match '^image (\S+)@(sha256:[0-9a-f]{64})$') {
                [pscustomobject]@{ Repository = $repo; Version = "$($tag.Version)"; Name = $Matches[1]; Digest = $Matches[2] }
            }
        })
    if ($images.Count -eq 0) { throw "v$($tag.Version) of $repo names no image by digest" }
    $images
}

foreach ($name in $Release.Keys) {
    if ($repositories -notcontains $name) { throw "-Release names $name, which releases no image of the platform" }
}

$composePath = (Resolve-Path $ComposeFile).Path
$original = [IO.File]::ReadAllText($composePath)
$text = $original

$pins = @(foreach ($repo in $repositories) { Get-ReleaseImages $repo $Release[$repo] })
foreach ($pin in $pins) {
    # The image's one line, whatever it names now: no tag, a tag, a tag and a digest.
    $pattern = '(?m)^([ \t]*image:[ \t]*)' + [regex]::Escape($pin.Name) + '(?::[^\s@]+)?(?:@sha256:[0-9a-f]{64})?[ \t]*$'
    $count = [regex]::Matches($text, $pattern).Count
    if ($count -ne 1) { throw "$(Split-Path $composePath -Leaf) names $($pin.Name) on $count lines, not one" }
    $text = [regex]::Replace($text, $pattern, '${1}' + "$($pin.Name):$($pin.Version)@$($pin.Digest)")
}

# Every image of the platform's own is one a release read now names: a line none names would keep what it held - an
# earlier release's digest beside newer services (a release whose tag left an image out), or none at all.
$named = @($pins.Name)
$unpinned = @([regex]::Matches($text, '(?m)^[ \t]*image:[ \t]*(ghcr\.io/' + [regex]::Escape($org) + '/[^\s:@]+)') |
    ForEach-Object { $_.Groups[1].Value } |
    Where-Object { $named -notcontains $_ })
if ($unpinned.Count -gt 0) { throw "no release names these images: $($unpinned -join ', ')" }

$pins | Format-Table Repository, Version, Name, Digest -AutoSize | Out-String | Write-Host

# The E2E suite: the full hash of the commit the host resolves, never a ref, which moves.
$e2eCommit = "$(Invoke-Gh api "repos/$org/tbgp-platform-host/commits/$E2ERevision" --jq '.sha')".Trim()
if ($e2eCommit -notmatch '^[0-9a-f]{40}$') { throw "tbgp-platform-host resolved $E2ERevision to no commit: '$e2eCommit'" }
$workflowPath = (Resolve-Path $WorkflowFile).Path
$workflowOriginal = [IO.File]::ReadAllText($workflowPath)
$revisionPattern = '(?m)^([ \t]*E2E_REVISION:[ \t]*)\S*[ \t]*$'
$count = [regex]::Matches($workflowOriginal, $revisionPattern).Count
if ($count -ne 1) { throw "$(Split-Path $workflowPath -Leaf) names E2E_REVISION on $count lines, not one" }
$workflow = [regex]::Replace($workflowOriginal, $revisionPattern, '${1}' + $e2eCommit)
Write-Host "E2E suite: tbgp-platform-host@$e2eCommit ($E2ERevision)"

$changes = @(@(
        @{ Path = $composePath; Text = $text; Original = $original; What = 'pin the images above' },
        @{ Path = $workflowPath; Text = $workflow; Original = $workflowOriginal; What = "pin the E2E suite at $e2eCommit" }
    ) | Where-Object { $_.Text -ne $_.Original })
if ($changes.Count -eq 0) {
    Write-Host 'The release pins these already.'
    return
}
foreach ($change in $changes) {
    if ($PSCmdlet.ShouldProcess($change.Path, $change.What)) {
        [IO.File]::WriteAllText($change.Path, $change.Text, [Text.UTF8Encoding]::new($false))
        Write-Host "Pinned in $($change.Path) - review the diff."
    }
}
