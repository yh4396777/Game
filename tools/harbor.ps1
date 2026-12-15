$ErrorActionPreference = 'Stop'
$entry = Join-Path $PSScriptRoot 'play.py'
if (Get-Command py -CommandType Application -ErrorAction SilentlyContinue) {
    & py -3 -X utf8 $entry @args
} elseif (Get-Command python3 -CommandType Application -ErrorAction SilentlyContinue) {
    & python3 -X utf8 $entry @args
} else {
    & python -X utf8 $entry @args
}
exit $LASTEXITCODE
