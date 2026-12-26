#Requires -Version 5.1
<#
.SYNOPSIS
    Writes the release page of a platform release: what is new, in plain words; what ships together, each component
    linked to its own release; what checked it; how to run it; then everything in the release.

.DESCRIPTION
    Made of this repository's own files only, as they are at the release's tag: the release's section of CHANGELOG.md
    (its text before the first subsection is the page's head, the subsections fold under "Everything in this release"),
    the platform's own images in compose.yaml, the libraries' and the contracts' versions in release-train.md, the E2E suite's
    commit in the release check's workflow. Anything missing stops it, so a page never goes out with a hole in it.
    The release workflow runs it at a new tag; a page made later may take the changelog of a newer commit (-ChangelogRef),
    whose wording of a released section may read better - its facts stay those of the tag.

.EXAMPLE
    pwsh scripts/release-notes.ps1 -Tag platform-v0.4.1 -OutFile release-notes.md
#>
param(
    [Parameter(Mandatory)][string]$Tag,
    [Parameter(Mandatory)][string]$OutFile,
    [string]$ChangelogRef = $Tag,
    [string]$Repository
)
$ErrorActionPreference = 'Stop'
# Windows PowerShell knows the script's folder only from here on, not in the parameters' defaults.
if (-not $Repository) { $Repository = Split-Path -Parent $PSScriptRoot }

if ($Tag -notmatch '^platform-v(\d+\.\d+\.\d+)$') { throw "not a platform release tag: $Tag" }
$version = $Matches[1]
# The libraries live in an organization of their own: they know no product.
$librariesOrganization = 'platform-shared'

# git's output is UTF-8; Windows PowerShell would read it in the console's code page.
$previousEncoding = [Console]::OutputEncoding
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false
try {
    function Get-FileAt([string]$ref, [string]$path) {
        $lines = @(git -C $Repository show "${ref}:$path" 2>$null)
        if ($LASTEXITCODE -ne 0) { throw "$path is not at $ref" }
        return $lines
    }
    # The first line from $from on that starts with $prefix, or the count of the lines when none does.
    function Find-Line([string[]]$lines, [int]$from, [string]$prefix) {
        for ($i = $from; $i -lt $lines.Count; $i++) { if ($lines[$i].StartsWith($prefix)) { return $i } }
        return $lines.Count
    }

    # The release's section of the changelog: its head (before the first subsection) and the rest.
    [string[]]$changelog = Get-FileAt $ChangelogRef 'CHANGELOG.md'
    $start = Find-Line $changelog 0 "## [$version]"
    if ($start -eq $changelog.Count) { throw "CHANGELOG.md at $ChangelogRef has no section for $version" }
    $end = Find-Line $changelog ($start + 1) '## ['
    if ($end -le $start + 1) { throw "the section for $version in CHANGELOG.md is empty" }
    [string[]]$section = $changelog[($start + 1)..($end - 1)]
    $firstSubsection = Find-Line $section 0 '### '
    $head = (@($section | Select-Object -First $firstSubsection) -join "`n").Trim()
    $rest = (@($section | Select-Object -Skip $firstSubsection) -join "`n").Trim()
    if (-not $head) { throw "the section for $version in CHANGELOG.md has no text before its first subsection" }

    # The components, as compose.yaml pins them at the tag, each released by the repository of its image's name - but the
    # player's web app, by the web apps' one; it ships since 0.5.0.
    $components = [ordered]@{
        'identity-service' = 'Identity Service'; 'chat-service' = 'Chat Service'; 'game-service' = 'Game Service'
        'notification-service' = 'Notification Service'; 'user-bff' = 'User BFF'; 'admin-bff' = 'Admin BFF'
    }
    $webApp = 'user-web-app'
    $hasWebApp = [version]$version -ge [version]'0.5.0'
    if ($hasWebApp) { $components[$webApp] = "The player's web app" }
    $pinned = @{}
    $organization = $null
    foreach ($line in Get-FileAt $Tag 'compose.yaml') {
        if ($line -match 'image:\s*ghcr\.io/([^/]+)/tbgp-([a-z-]+):(\d+\.\d+\.\d+)@sha256:') {
            $organization = $Matches[1]
            $pinned[$Matches[2]] = $Matches[3]
        }
    }
    $rows = foreach ($key in $components.Keys) {
        if (-not $pinned.ContainsKey($key)) { throw "compose.yaml at $Tag pins no image of tbgp-$key" }
        $releasedBy = if ($key -eq $webApp) { 'tbgp-frontend' } else { "tbgp-$key" }
        "| $($components[$key]) | [$($pinned[$key])](https://github.com/$organization/$releasedBy/releases/tag/v$($pinned[$key])) |"
    }

    # The libraries and the contracts, as the release train names them for this release.
    [string[]]$train = Get-FileAt $Tag 'release-train.md'
    $current = Find-Line $train 0 '## Current release'
    if ($current -eq $train.Count) { throw "release-train.md at $Tag has no current release" }
    $next = Find-Line $train ($current + 1) '## '
    function Get-TrainVersion([string]$name) {
        $row = $train[$current..$next] | Where-Object { $_.StartsWith('|') -and $_.Contains($name) } | Select-Object -First 1
        if ($row -notmatch '\*\*(\d+\.\d+\.\d+)\*\*') { throw "release-train.md at $Tag names no version of $name" }
        return $Matches[1]
    }
    $libraries = Get-TrainVersion 'Platform.Shared'
    $contracts = Get-TrainVersion 'TurnBasedGame.Contracts'
    $rows += "| Platform.Shared libraries | [$libraries](https://github.com/$librariesOrganization/platform-libs/releases/tag/v$libraries) |"
    $rows += "| TurnBasedGame.Contracts | [$contracts](https://github.com/$organization/tbgp-contracts/releases/tag/v$contracts) |"

    # The E2E suite that checked the release.
    $check = (Get-FileAt $Tag '.github/workflows/release-check.yml') -join "`n"
    if ($check -notmatch 'E2E_REVISION:\s*([0-9a-f]{40})') { throw "the release check at $Tag pins no E2E revision" }
    $suite = $Matches[1]
    $opened = if ($hasWebApp) { ', and the web app opened there in a real browser by its own tests' } else { '' }

    $fence = '```'
    $page = @"
$head

### What ships together

| Component | Version |
|---|---|
$($rows -join "`n")

Checked on every pull request of the release by the platform host's end-to-end suite at
[``$($suite.Substring(0, 7))``](https://github.com/$organization/tbgp-platform-host/tree/$suite): the platform brought up
on these very images and driven through its edge$opened.

### Run it

${fence}
git clone https://github.com/$organization/tbgp-deploy.git
cd tbgp-deploy
git checkout $Tag
docker compose up -d --wait
${fence}

The player app answers at ``http://localhost``, sign-in at ``http://auth.localhost``, the admin app's gateway - its pages
are still to come - at ``http://admin.localhost``. The images are public: they pull with no sign-in.
"@
    if ($rest) {
        # A here-string drops its last line break: the blank line before the block is put back by hand.
        $page += "`n" + @"

<details>
<summary>Everything in this release</summary>

$rest

</details>
"@
    }
    [IO.File]::WriteAllText($OutFile, $page.Replace("`r`n", "`n") + "`n", (New-Object System.Text.UTF8Encoding $false))
}
finally {
    [Console]::OutputEncoding = $previousEncoding
}
