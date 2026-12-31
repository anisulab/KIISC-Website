# Backs up the live Supabase database (and the public website images) to a
# dated folder OUTSIDE the repository, by default E:\KIISC-backups.
#
# The backup holds personal data (staff, students, guardians). Never commit it,
# never upload it to GitHub, and keep a copy somewhere safe (an external drive
# or the school's private cloud folder).
#
# Needs: PostgreSQL 17+ command-line tools (pg_dump, psql), and a one-time
# `npx supabase@latest link`, which saves the connection address used here.
# The database password is asked for on every run and is not stored.
#
# Usage (PowerShell, from E:\KIISC):
#   powershell -ExecutionPolicy Bypass -File scripts\backup-db.ps1

param(
  [string]$OutRoot = (Join-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) 'KIISC-backups')
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent

function Find-PgTool([string]$name) {
  $cmd = Get-Command $name -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  # A wildcard folder plus -Filter finds nothing in Windows PowerShell 5.1, so match the full path.
  $found = Get-ChildItem "C:\Program Files\PostgreSQL\*\bin\$name.exe" -ErrorAction SilentlyContinue |
    Sort-Object { [int]($_.Directory.Parent.Name -replace '\D', '') } -Descending |
    Select-Object -First 1
  if ($found) { return $found.FullName }
  throw "$name was not found. Install the PostgreSQL 17 command-line tools first (see docs\OPERATIONS.md, section 2)."
}

$pgDump = Find-PgTool 'pg_dump'
$psql = Find-PgTool 'psql'
$major = [int](((& $pgDump --version) -replace '^\D*(\d+).*$', '$1'))
if ($major -lt 17) { throw "pg_dump $major is too old for this database (PostgreSQL 17). Install version 17 or newer." }

$poolerFile = Join-Path $repo 'supabase\.temp\pooler-url'
$refFile = Join-Path $repo 'supabase\.temp\project-ref'
if (-not (Test-Path $poolerFile)) { throw 'Connection address not found. Run: npx supabase@latest link --project-ref <ref>' }
$url = [Uri]((Get-Content $poolerFile -Raw).Trim())
$dbHost = $url.Host
$dbPort = if ($url.Port -gt 0) { $url.Port } else { 5432 }
$dbUser = [Uri]::UnescapeDataString($url.UserInfo.Split(':')[0])
$dbName = $url.AbsolutePath.TrimStart('/')
$ref = (Get-Content $refFile -Raw).Trim()

$stamp = Get-Date -Format 'yyyy-MM-dd_HHmm'
$out = Join-Path $OutRoot $stamp
New-Item -ItemType Directory -Force -Path $out | Out-Null

$secure = Read-Host "Database password for project $ref (not stored)" -AsSecureString
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try {
  $env:PGPASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
  $env:PGSSLMODE = 'require'
  $conn = @('-h', $dbHost, '-p', "$dbPort", '-U', $dbUser, '-d', $dbName)

  Write-Host '1/4 Table structure...'
  & $pgDump @conn --schema-only --no-owner -n public -f (Join-Path $out 'schema.sql')
  if ($LASTEXITCODE -ne 0) { throw 'Structure backup failed (check the password).' }

  Write-Host '2/4 School data...'
  & $pgDump @conn --data-only --no-owner -n public -f (Join-Path $out 'data-public.sql')
  if ($LASTEXITCODE -ne 0) { throw 'Data backup failed.' }

  Write-Host '3/4 Login accounts and file records...'
  & $pgDump @conn --data-only --no-owner -t auth.users -t auth.identities -t auth.mfa_factors `
    -t storage.buckets -t storage.objects -f (Join-Path $out 'data-auth-storage.sql')
  if ($LASTEXITCODE -ne 0) { throw 'Account backup failed.' }

  Write-Host '4/4 Website images (public-assets)...'
  $names = & $psql @conn -At -c "select name from storage.objects where bucket_id = 'public-assets' order by name"
  if ($LASTEXITCODE -ne 0) { throw 'Could not list website images.' }
  $files = 0
  foreach ($name in @($names | Where-Object { $_ })) {
    $target = Join-Path (Join-Path $out 'public-assets') ($name -replace '/', '\')
    New-Item -ItemType Directory -Force -Path (Split-Path $target -Parent) | Out-Null
    $encoded = ($name.Split('/') | ForEach-Object { [Uri]::EscapeDataString($_) }) -join '/'
    Invoke-WebRequest -UseBasicParsing -Uri "https://$ref.supabase.co/storage/v1/object/public/public-assets/$encoded" -OutFile $target
    $files++
  }
}
finally {
  Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue
  [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
}

$size = (Get-ChildItem $out -Recurse -File | Measure-Object Length -Sum).Sum
Write-Host ''
Write-Host "Backup saved: $out"
Write-Host ("Size: {0:N0} KB, website images: {1}" -f ($size / 1KB), $files)
Write-Host 'Files in the private buckets (admission and student documents, learning resources) are not included.'
Write-Host 'Copy this folder to an external drive or the school''s private cloud folder.'
