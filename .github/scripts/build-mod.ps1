#Requires -Version 7.4
<#
.SYNOPSIS
  CI 与本地复现用的 Mod 构建、校验与 ZIP 打包脚本。

.DESCRIPTION
  在仓库根目录运行，需设置环境变量 GodotPath（Godot 4.5.1 Mono）并安装 .NET 9 SDK、Node.js 24。
  脚本会依次校验 libs/ 下的 Refasmer 纯元数据 Stub、运行 preview/play 的 Node 测试、
  用 Godot headless 检查 frame.gd、构建 Release、执行 verify.mjs --bundle-only，
  最后生成 dist/Sts2DynamicCards-<版本|ci>.zip 及其 .sha256 校验文件。

.EXAMPLE
  $env:GodotPath = 'D:/Godot/Godot_v4.5.1-stable_mono_win64_console.exe'
  ./.github/scripts/build-mod.ps1
  ./.github/scripts/build-mod.ps1 -Tag v0.2.0-rc.1  # 临时覆盖清单版本，打包后自动恢复
#>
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
