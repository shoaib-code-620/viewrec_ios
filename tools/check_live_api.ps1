# Read-only check of the live ViewRec API. Run it yourself:
#   powershell -ExecutionPolicy Bypass -File D:\office_work\viewrec_flutter\tools\check_live_api.ps1
#
# It asks for the account email and password in YOUR terminal. It signs in, then makes GET requests only:
# nothing is created, changed or deleted. It prints each endpoint's status and the NAMES of the fields it returns
# and how many items there are, never the values, so the output is safe to paste back.
# The sign-in token is kept in memory only and is never written to disk.

$base = 'https://viewrec.com/api/v1'
$email = Read-Host 'Account email'
$secure = Read-Host 'Password' -AsSecureString
$password = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure))

function Show-Keys($v) {
  if ($null -eq $v) { return 'no body' }
  if ($v -is [System.Array]) {
    if ($v.Count -eq 0) { return '0 items' }
    $first = $v[0]
    if ($first -is [psobject] -and $first.PSObject.Properties) { return "$($v.Count) items; fields: " + (($first.PSObject.Properties.Name) -join ', ') }
    return "$($v.Count) items"
  }
  if ($v -is [psobject] -and $v.PSObject.Properties) { return 'fields: ' + (($v.PSObject.Properties.Name) -join ', ') }
  return "$v".Substring(0, [Math]::Min(40, "$v".Length))
}

Write-Host "`nSigning in..." -ForegroundColor Cyan
try {
  $login = Invoke-RestMethod -Method Post -Uri "$base/auth/login" -ContentType 'application/json' -Body (@{ email = $email; password = $password } | ConvertTo-Json) -TimeoutSec 30
} catch {
  $code = if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { 'no answer' }
  Write-Host "Sign-in failed: HTTP $code" -ForegroundColor Red
  exit 1
}
$password = $null
Write-Host ('Sign-in answered. Fields: ' + (($login.PSObject.Properties.Name) -join ', '))
$token = $login.accessToken
if (-not $token) { $token = $login.token }
if (-not $token) {
  Write-Host 'No access token in the answer (a two-step code may be needed). Stopping here.' -ForegroundColor Yellow
  exit 0
}

$headers = @{ Authorization = "Bearer $token" }
$paths = @('me', 'overview', 'customers', 'videos', 'leads', 'notifications', 'insights', 'insights/media?days=30', 'posts', 'accounts', 'automations', 'profile', 'billing',
  'feed', 'stories', 'gallery/folders', 'gallery/items', 'bundles', 'templates', 'verification', 'review-requests', 'referrals', 'video-settings',
  'embeds', 'review-links', 'support/thread', 'security', 'workspaces')
Write-Host ''
foreach ($p in $paths) {
  try {
    $r = Invoke-RestMethod -Uri "$base/$p" -Headers $headers -TimeoutSec 30
    '{0,-24} 200  {1}' -f $p, (Show-Keys $r)
  } catch {
    $code = if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { 'no answer' }
    '{0,-24} {1}' -f $p, $code
  }
}
Write-Host "`nDone. Only GET requests were made." -ForegroundColor Green
