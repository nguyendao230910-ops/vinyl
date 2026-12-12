#!/usr/bin/env bash
# Sideloadly IPA Build Automation
# Run this script ONCE to set up everything. It will prompt for your secrets.

set -euo pipefail

REPO_DIR="/home/cain/MDVinylClone"
cd "$REPO_DIR"

echo "╔══════════════════════════════════════════════════════════════╗"
echo "║  MD Vinyl Clone → Sideloadly IPA Build Setup                 ║"
echo "╚══════════════════════════════════════════════════════════════╝"
echo ""

# 1. Get GitHub repo
GH_REPO=$(git remote get-url origin 2>/dev/null | sed -E 's/.*github.com[:/](.+)\.git/\1/' || echo "")
if [[ -z "$GH_REPO" ]]; then
    read -rp "Enter GitHub repo (owner/repo, e.g., cain/vinyl): " GH_REPO
fi
echo "✓ GitHub Repo: $GH_REPO"

# 2. Prompt for secrets (only what user must provide)
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "REQUIRED: Paste these 4 values (get from your Mac):"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

read -rp "APPLE_TEAM_ID (10 chars, e.g., ABC123DEFG): " APPLE_TEAM_ID
read -rp "P12_PASSWORD (your .p12 export password): " P12_PASSWORD

echo ""
echo "For the next two, run on your Mac and paste the OUTPUT:"
echo "  base64 -i your-cert.p12 | pbcopy"
echo "  base64 -i your-profile.mobileprovision | pbcopy"
echo ""

read -rp "P12_CERT (base64): " P12_CERT
read -rp "PROVISIONING_PROFILE (base64): " PROVISIONING_PROFILE

# 3. Validate inputs
[[ -z "$APPLE_TEAM_ID" ]] && { echo "✗ APPLE_TEAM_ID required"; exit 1; }
[[ -z "$P12_PASSWORD" ]] && { echo "✗ P12_PASSWORD required"; exit 1; }
[[ -z "$P12_CERT" ]] && { echo "✗ P12_CERT required"; exit 1; }
[[ -z "$PROVISIONING_PROFILE" ]] && { echo "✗ PROVISIONING_PROFILE required"; exit 1; }

# 4. Set GitHub secrets via gh CLI
echo ""
echo "Setting GitHub secrets..."
gh secret set APPLE_TEAM_ID --body "$APPLE_TEAM_ID" --repo "$GH_REPO"
gh secret set P12_PASSWORD --body "$P12_PASSWORD" --repo "$GH_REPO"
gh secret set P12_CERT --body "$P12_CERT" --repo "$GH_REPO"
gh secret set PROVISIONING_PROFILE --body "$PROVISIONING_PROFILE" --repo "$GH_REPO"
echo "✓ All 4 secrets uploaded"

# 5. Commit & push
echo ""
echo "Committing and pushing..."
git add .github/workflows/build-ipa.yml project.yml MDVinylClone/Resources/Info.plist MDVinylWidget/Resources/Info.plist scripts/setup-sideloadly.sh 2>/dev/null || true
git commit -m "ci: add sideloadly build workflow with xcodegen" 2>/dev/null || echo "No changes to commit"
git push origin main 2>/dev/null || git push origin master 2>/dev/null || echo "Push manually if needed"

# 6. Trigger build
echo ""
echo "Triggering build..."
gh workflow run build-ipa.yml --repo "$GH_REPO"
echo "✓ Build started!"

# 7. Instructions
cat << EOF

╔══════════════════════════════════════════════════════════════╗
║  DONE! Build is running on GitHub Actions                    ║
╚══════════════════════════════════════════════════════════════╝

Watch progress:
  gh run watch --repo $GH_REPO

Or open in browser:
  https://github.com/$GH_REPO/actions

When build completes (3-5 min):
  1. Download IPA:
     gh run download --repo $GH_REPO --name MDVinylClone-ipa

  2. Install via Sideloadly:
     ./Sideloadly-linux-x64.AppImage
     # Select device → Select IPA → Apple ID → Start

  3. On iPhone: Settings → General → VPN & Device Management → Trust your Apple ID

EOF