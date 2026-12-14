#!/bin/sh
# Check everything this app needs before you try to run it.
#
#   cd ~/mahi_flutter && sh doctor.sh
#
# Reads nothing it should not and prints no key. Each check says what is wrong
# and what to do about it, because "it doesn't work" is not a diagnosis.
cd "$(dirname "$0")" || exit 1

ok=0; bad=0
yes() { echo "  OK    $1"; ok=$((ok+1)); }
no()  { echo "  FAIL  $1"; echo "        -> $2"; bad=$((bad+1)); }
warn(){ echo "  ?     $1"; echo "        -> $2"; }

echo
echo "Study Desk — checking this machine"
echo "=================================="

echo
echo "1. Tools"
if command -v flutter >/dev/null 2>&1; then
  yes "flutter is installed ($(flutter --version 2>/dev/null | head -1))"
else
  no "flutter is not installed" "https://docs.flutter.dev/get-started/install, then run: flutter doctor"
fi
command -v curl >/dev/null 2>&1 && yes "curl is available" \
  || no "curl is missing" "install curl, or skip checks 3 and 4"

echo
echo "2. Your .env"
if [ ! -f .env ]; then
  no ".env is missing from $(pwd)" "cp .env.example .env, then fill in the two values from Supabase -> Project Settings -> API Keys"
else
  yes ".env exists"
  . ./.env 2>/dev/null
  case "$VITE_SUPABASE_URL" in
    https://*.supabase.co) yes "VITE_SUPABASE_URL looks right ($VITE_SUPABASE_URL)" ;;
    "") no "VITE_SUPABASE_URL is empty" "Supabase -> Project Settings -> API Keys -> Project URL" ;;
    *)  no "VITE_SUPABASE_URL is not a Supabase address" "it should look like https://abcdefgh.supabase.co" ;;
  esac
  n=$(printf %s "$VITE_SUPABASE_ANON_KEY" | wc -c | tr -d ' ')
  if [ "$n" -gt 20 ]; then
    yes "VITE_SUPABASE_ANON_KEY is present ($n characters)"
  else
    no "VITE_SUPABASE_ANON_KEY is missing or too short" "copy the key marked anon / public (or Publishable), NOT service_role"
  fi
  if grep -qE 'service_role|sb_secret_|sk-ant-' .env; then
    no "there is a SECRET key in .env" "remove it. The service_role key bypasses row-level security and the Anthropic key belongs only in Supabase -> Edge Functions -> Secrets"
  else
    yes "no secret keys in .env — correct"
  fi
fi

echo
echo "3. Can this machine reach your Supabase project?"
if [ -n "$VITE_SUPABASE_URL" ] && command -v curl >/dev/null 2>&1; then
  code=$(curl -s -o /dev/null -w '%{http_code}' -m 20 \
    -H "apikey: $VITE_SUPABASE_ANON_KEY" \
    "$VITE_SUPABASE_URL/rest/v1/" 2>/dev/null)
  case "$code" in
    200|404) yes "the project answers and accepts the key (HTTP $code)" ;;
    401|403) no "the project refused the key (HTTP $code)" "the anon key is wrong, or the legacy key was disabled. Copy it again from Project Settings -> API Keys" ;;
    000)     no "no answer at all" "either no internet, or the project is PAUSED. Open the Supabase dashboard and resume it" ;;
    5*)      warn "the project answered HTTP $code" "it may be waking up. Wait a minute and run this again" ;;
    *)       warn "unexpected answer HTTP $code" "open $VITE_SUPABASE_URL in a browser and see what it says" ;;
  esac
else
  warn "skipped" "needs VITE_SUPABASE_URL and curl"
fi

echo
echo "4. Is the tutor function deployed?"
if [ -n "$VITE_SUPABASE_URL" ] && command -v curl >/dev/null 2>&1; then
  code=$(curl -s -o /dev/null -w '%{http_code}' -m 20 -X POST \
    -H "content-type: application/json" -d '{}' \
    "$VITE_SUPABASE_URL/functions/v1/tutor" 2>/dev/null)
  case "$code" in
    401) yes "deployed, and it refused an unauthenticated call (HTTP 401) — exactly right" ;;
    404) no "not deployed (HTTP 404)" "run: supabase functions deploy tutor" ;;
    500) no "deployed but misconfigured (HTTP 500)" "ANTHROPIC_API_KEY is probably unset in Supabase -> Edge Functions -> Secrets" ;;
    000) warn "no answer" "same as check 3 — offline or paused" ;;
    *)   warn "answered HTTP $code" "not necessarily wrong; sign in to the app and see what it says" ;;
  esac
else
  warn "skipped" "needs VITE_SUPABASE_URL and curl"
fi

echo
echo "5. Reminders this script cannot check for you"
echo "   - FREE_MODE=true must be set in Supabase -> Edge Functions -> Secrets,"
echo "     or every account locks out 14 days after its first sign-in."
echo "   - The Anthropic account needs credit, and its key must not be expired."

echo
echo "=================================="
if [ "$bad" -eq 0 ]; then
  echo "Nothing blocking. Start it with:   sh run.sh"
else
  echo "$bad thing(s) to fix above, then run this again."
fi
echo
[ "$bad" -eq 0 ]
