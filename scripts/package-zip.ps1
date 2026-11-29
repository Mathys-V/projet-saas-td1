# ==============================================================================
# SCRIPT DE CRÉATION DE L'ARCHIVE ZIP DU PROJET (PARTIE II)
# ==============================================================================

$ProgressPreference = 'SilentlyContinue'

$archiveName = "projet-saas-mongodb-partie2.zip"
$destination = Join-Path (Get-Location) $archiveName

if (Test-Path $destination) {
    Remove-Item $destination -Force
}

Write-Host "📦 Création de l'archive $archiveName pour les livrables..." -ForegroundColor Cyan

# Éléments à inclure dans l'archive
$includeItems = @(
    "compose.yml",
    "Dockerfile",
    "package.json",
    "package-lock.json",
    "next.config.js",
    "tailwind.config.js",
    "postcss.config.js",
    "jsconfig.json",
    "README.md",
    ".dockerignore",
    ".gitignore",
    "config",
    "scripts",
    "src",
    "docs"
)

# Créer un dossier temporaire
$tempDir = Join-Path ([System.IO.Path]::GetTempPath()) ("saas_zip_" + [System.Guid]::NewGuid().ToString().Substring(0, 8))
New-Item -ItemType Directory -Path $tempDir | Out-Null

try {
    foreach ($item in $includeItems) {
        if (Test-Path $item) {
            Copy-Item -Path $item -Destination $tempDir -Recurse -Force
        }
    }

    # Création du ZIP
    Compress-Archive -Path "$tempDir\*" -DestinationPath $destination -CompressionLevel Optimal -Force
    Write-Host "✅ Archive générée avec succès : $destination" -ForegroundColor Green
    $fileSize = (Get-Item $destination).Length / 1MB
    Write-Host "   Taille de l'archive : $([Math]::Round($fileSize, 2)) Mo" -ForegroundColor Yellow
}
finally {
    if (Test-Path $tempDir) {
        Remove-Item $tempDir -Recurse -Force
    }
}
