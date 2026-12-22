#!/usr/bin/env bash
# SI:BA 광장 웨이팅 패널·EVENT 위치 UI만 운영 배포 (사용자 PC에서 실행)
# Supabase DB·Edge Functions·인스타그램은 건드리지 않습니다. 웹 파일만 올립니다.
# 사용: online-bar 저장소 폴더에서  bash deploy-ui-only.sh
# 필요: git, node/npm, `npx wrangler login`이 된 상태
set -euo pipefail
WT=../siba-ui-deploy
git fetch origin claude/beta-ui-only
rm -rf "$WT"; git worktree prune
git worktree add --detach "$WT" origin/claude/beta-ui-only
cd "$WT"
npm ci
# 아래 두 값은 이미 운영 사이트에 공개된 주소·공개키입니다(비밀키 아님).
EXPO_PUBLIC_SUPABASE_URL=https://henpyouudgzkksniplnu.supabase.co \
EXPO_PUBLIC_SUPABASE_KEY=sb_publishable_QbeENe7eXwmDGmbtByOobA_p5WlUJI8 \
EXPO_PUBLIC_BAR_SERVER=on \
npx expo export --platform web
rm -f dist/legal/terms.html dist/legal/privacy.html
CLOUDFLARE_ACCOUNT_ID=332b2bca187865fbfd47970fde5fdabc \
npx wrangler pages deploy dist --project-name onlinebar-beta --branch main \
  --commit-hash 9218ce2 --commit-message "plaza waiting panel + EVENT top-right (UI only)" --commit-dirty=true
echo "완료. 위에 나온 배포 주소(https://xxxxxxxx.onlinebar-beta.pages.dev)를 Claude에게 알려 주세요."
