$ErrorActionPreference = "Stop"

# Load local .env if present (never commit .env to Git!)
$envFile = Join-Path $PSScriptRoot "..\.env"
if (Test-Path $envFile) {
  Get-Content $envFile | ForEach-Object {
    $line = $_.Trim()
    if ($line -and -not $line.StartsWith("#") -and $line.Contains("=")) {
      $parts = $line.Split("=", 2)
      $k = $parts[0].Trim()
      $v = $parts[1].Trim().Trim('"').Trim("'")
      if (-not [Environment]::GetEnvironmentVariable($k)) {
        [Environment]::SetEnvironmentVariable($k, $v, "Process")
      }
    }
  }
}

$supabaseUrl = [Environment]::GetEnvironmentVariable("SUPABASE_URL")
$supabaseAnonKey = [Environment]::GetEnvironmentVariable("SUPABASE_ANON_KEY")
$aiBaseUrl = [Environment]::GetEnvironmentVariable("SOLATERRA_AI_BASE_URL")

if (-not $supabaseUrl -or $supabaseUrl -match "YOUR_PROJECT_REF") {
  Write-Error "SUPABASE_URL belum diatur. Isi di .env lokal atau environment variable sebelum build production."
  exit 1
}
if (-not $supabaseAnonKey -or $supabaseAnonKey -match "YOUR_SUPABASE_ANON_KEY") {
  Write-Error "SUPABASE_ANON_KEY belum diatur. Isi di .env lokal atau environment variable sebelum build production."
  exit 1
}

$argsList = @(
  "build", "web", "--release",
  "--dart-define=SUPABASE_URL=$($supabaseUrl.TrimEnd('/'))",
  "--dart-define=SUPABASE_ANON_KEY=$supabaseAnonKey"
)
if ($aiBaseUrl) {
  $argsList += "--dart-define=SOLATERRA_AI_BASE_URL=$($aiBaseUrl.TrimEnd('/'))"
}

Write-Host "==> Building Flutter Web (release) with production Supabase config..."
& "D:\flutter\bin\flutter.bat" @argsList
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Write-Host "==> Production Web build complete: build/web"
