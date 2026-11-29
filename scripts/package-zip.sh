#!/bin/bash
# ==============================================================================
# SCRIPT DE CRÉATION DE L'ARCHIVE ZIP DU PROJET (PARTIE II - Bash)
# ==============================================================================

ARCHIVE_NAME="projet-saas-mongodb-partie2.zip"
rm -f "$ARCHIVE_NAME"

echo "📦 Création de l'archive $ARCHIVE_NAME pour les livrables..."

zip -r "$ARCHIVE_NAME" \
    compose.yml \
    Dockerfile \
    package.json \
    package-lock.json \
    next.config.js \
    tailwind.config.js \
    postcss.config.js \
    jsconfig.json \
    README.md \
    .dockerignore \
    .gitignore \
    config/ \
    scripts/ \
    src/ \
    docs/ \
    -x "node_modules/*" ".next/*"

echo "✅ Archive générée avec succès : $ARCHIVE_NAME"
ls -lh "$ARCHIVE_NAME"
