#Requires -Version 7.4
# Run from the repository root with GodotPath set.
param([string]$Tag)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$mod = 'Sts2DynamicCards'
if ($Tag -and $Tag -cnotmatch '\Av[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?\z') {
  throw "Expected a version such as v0.2.0 or v0.2.0-rc.1, got '$Tag'"
}

# Refasmer stubs contain metadata only. Reject accidental runtime DLLs.
foreach ($name in 'sts2', '0Harmony') {
  $file = Get-Item "libs/$name.dll"
  $pe = [System.Reflection.PortableExecutable.PEReader]::new($file.OpenRead())
  try {
    $metadata = [System.Reflection.Metadata.PEReaderExtensions]::GetMetadataReader($pe)
    if ($metadata.GetString($metadata.GetAssemblyDefinition().Name) -cne $name) {
      throw "Unexpected assembly in $file"
    }
    foreach ($handle in $metadata.MethodDefinitions) {
      if ($metadata.GetMethodDefinition($handle).RelativeVirtualAddress) {
        throw "$file contains executable methods. Regenerate the API stubs with Refasmer."
      }
    }
  } finally {
    $pe.Dispose()
  }
}

node --test tests/preview.test.mjs tests/play.test.mjs
& $env:GodotPath --headless --check-only --script res://Sts2DynamicCardsCode/frame.gd
$path = (Resolve-Path "$mod.json").Path
$original = [IO.File]::ReadAllBytes($path)
$manifest = Get-Content -Raw $path | ConvertFrom-Json
$overrideVersion = $Tag -and $manifest.version -cne $Tag
try {
  if ($overrideVersion) {
    $manifest.version = $Tag
    $manifest | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $path -Encoding utf8NoBOM
  }
  dotnet build Sts2DynamicCards.csproj -c Release -p:ContinuousIntegrationBuild=true "-p:GodotPath=$env:GodotPath"
  node scripts/verify.mjs --bundle-only
  $bundle = "dist/$mod"
  if ((Get-Content -Raw "$bundle/$mod.json" | ConvertFrom-Json).version -cne $manifest.version) {
    throw 'Incorrect version in the exported manifest'
  }
} finally {
  if ($overrideVersion) { [IO.File]::WriteAllBytes($path, $original) }
}

$suffix = $Tag ? $Tag : 'ci'
$archive = "$mod-$suffix.zip"
$files = 'dll', 'json', 'pck' | ForEach-Object { "$bundle/$mod.$_" }
Compress-Archive -LiteralPath $files -DestinationPath "dist/$archive" -Force
$zip = [IO.Compression.ZipFile]::OpenRead((Resolve-Path "dist/$archive").Path)
try {
  if ($zip.Entries.Count -ne $files.Count) { throw 'Unexpected ZIP contents' }
  foreach ($file in $files) {
    $entry = $zip.GetEntry((Split-Path -Leaf $file))
    $stream = $entry.Open()
    try {
      if ((Get-FileHash -InputStream $stream).Hash -ne (Get-FileHash $file).Hash) {
        throw "ZIP contents differ from $file"
      }
    } finally {
      $stream.Dispose()
    }
  }
} finally {
  $zip.Dispose()
}
$hash = (Get-FileHash "dist/$archive" -Algorithm SHA256).Hash.ToLowerInvariant()
"$hash  $archive`n" | Set-Content "dist/$archive.sha256" -Encoding ascii -NoNewline
Write-Host "Verified $mod $($manifest.version) and packaged dist/$archive"
