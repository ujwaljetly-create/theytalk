$ErrorActionPreference = 'Stop'
$path = Join-Path $PSScriptRoot '..\android\app\build.gradle.kts'
if (!(Test-Path -LiteralPath $path)) { throw 'Android Gradle file missing. Run flutter create first.' }
$source = [IO.File]::ReadAllText((Resolve-Path -LiteralPath $path).Path)
$pattern = '(?m)^[ \t]*kotlinOptions\s*\{\s*jvmTarget\s*=\s*(?:JavaVersion\.VERSION_17\.toString\(\)|"17")\s*\}[ \t]*\r?\n?'
if ($source -match $pattern) {
    $updated = [regex]::Replace($source, $pattern, '')
    $updated = $updated.TrimEnd() + "`r`n`r`n" + @'
kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}
'@ + "`r`n"
    Copy-Item -LiteralPath $path -Destination "$path.bak" -Force
    [IO.File]::WriteAllText((Resolve-Path -LiteralPath $path).Path, $updated, [Text.UTF8Encoding]::new($false))
    Write-Host 'Migrated JVM target to compilerOptions. Backup: build.gradle.kts.bak'
} elseif ($source -match 'compilerOptions\s*\{' -and $source -notmatch 'kotlinOptions\s*\{') {
    Write-Host 'Already migrated.'
} else {
    throw 'Unexpected Gradle layout; no changes made. Share android/app/build.gradle.kts for review.'
}
