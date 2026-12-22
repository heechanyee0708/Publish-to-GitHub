#!/usr/bin/env bash
# SI:BA claude/beta-retention 운영 적용 (사용자 PC에서 실행)
# 필요: git, node/npm, online-bar 저장소 폴더, `npx supabase login`·`npx wrangler login`이 된 상태
# 사용: bash deploy-retention.sh <운영 Supabase 프로젝트 ref>
# 예상과 다른 상태면 그 자리에서 멈춥니다. 추가 결제 없음, 푸시 알림은 켜지 않음(키를 넣지 않음).
set -euo pipefail
REF="${1:?운영 Supabase 프로젝트 ref를 넣어 주세요 (예: bash deploy-retention.sh abcdefghijklmnop)}"
MIG=20261222010000
STAMP=$(date +%Y%m%d-%H%M%S)
BACKUP_DIR="backup-$STAMP"

echo "== 1. 최신 코드 받기"
git fetch origin master claude/beta-retention
if ! git merge-base --is-ancestor origin/master origin/claude/beta-retention; then
  echo "중단: beta-retention이 master 위에 있지 않습니다. 확인이 필요합니다."; exit 1
fi

echo "== 2. 운영 DB 연결"
npx supabase link --project-ref "$REF"

echo "== 3. 적용 목록 확인 (retention 하나만 나와야 함)"
git checkout -q origin/claude/beta-retention
DRY=$(npx supabase db push --dry-run 2>&1 || true)
echo "$DRY"
if echo "$DRY" | grep -q "Remote database is up to date"; then
  echo "retention 마이그레이션은 이미 운영에 적용돼 있습니다. DB 단계는 건너뜁니다."; SKIP_DB=1
else
  PENDING=$(echo "$DRY" | grep -oE '[0-9]{14}_[a-z_]+\.sql' | sort -u)
  if [ "$PENDING" != "${MIG}_retention.sql" ]; then
    echo "중단: 적용 대기 목록이 예상과 다릅니다 → $PENDING"; exit 1
  fi
  SKIP_DB=0
fi

if [ "$SKIP_DB" = 0 ]; then
  echo "== 4. 백업 ($BACKUP_DIR)"
  mkdir -p "$BACKUP_DIR"
  npx supabase db dump --linked -f "$BACKUP_DIR/schema.sql"
  npx supabase db dump --linked --data-only -f "$BACKUP_DIR/data.sql"
  ls -la "$BACKUP_DIR"

  echo "== 5. 마이그레이션 적용"
  npx supabase db push

  echo "== 6. 권한 검사 (모든 값이 true여야 함)"
  npx supabase db query --linked -f supabase/checks/bar-permissions.sql 2>/dev/null \
    || echo "※ 이 CLI 버전은 db query가 없습니다. Supabase SQL Editor에서 supabase/checks/bar-permissions.sql을 실행해 모두 true인지 확인해 주세요."
fi

echo "== 7. master에 병합"
git checkout -q master
git pull -q origin master
git merge --no-ff --no-edit origin/claude/beta-retention
git push origin master

echo "== 8. 웹 빌드 (푸시 알림 키 없이 = 알림 기능 꺼짐)"
unset EXPO_PUBLIC_VAPID_KEY || true
npm ci
npx expo export --platform web
rm -f dist/legal/terms.html dist/legal/privacy.html

echo "== 9. Cloudflare 배포"
npx wrangler pages deploy dist --project-name onlinebar-beta --branch main --commit-dirty=true | tee "deploy-$STAMP.log"

echo
echo "완료. 위 로그의 배포 주소/ID를 Claude에게 알려 주세요. 백업: $BACKUP_DIR"
