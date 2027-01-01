#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
lock
load
tls=$STATE/tls
running=$(dc ps -q --status running nginx)
rollback(){
  if [[ -f $tls/.rollback.pem ]]; then
    mv -T "$tls/.rollback.pem" "$tls/active.pem"
  elif [[ -e $tls/.first-tls ]]; then
    rm -f "$tls/active.pem"
  fi
  rm -f "$tls/.first-tls"
  if [[ $running ]]; then dc exec -T nginx nginx -s reload; fi
}
if [[ -e $tls/.rollback.pem || -e $tls/.first-tls ]]; then rollback; fi
if [[ ${1:-} == --recover-only ]]; then exit 0; fi
if (( $# == 0 )); then
  read -rp 'مسیر کامل زنجیره گواهی: ' cert
  read -rp 'مسیر کامل کلید خصوصی: ' key
elif (( $# == 2 )); then
  cert=$1 key=$2
else
  die 'دو مسیر گواهی و کلید را وارد کنید'
fi
for host in "$MATRIX" "$WEB"; do
  openssl verify -purpose sslserver -verify_hostname "$host" -untrusted "$cert" "$cert"
done
openssl x509 -in "$cert" -checkend 86400 -noout
cert_pub=$(openssl x509 -in "$cert" -pubkey -noout)
key_pub=$(openssl pkey -in "$key" -passin pass: -pubout)
[[ $cert_pub == "$key_pub" ]] || die 'کلید با گواهی مطابقت ندارد'
{ cat "$cert"; printf '\n'; cat "$key"; } >"$tls/.candidate.pem"
expected=$(openssl x509 -in "$tls/.candidate.pem" -noout -fingerprint -sha256)
if [[ -f $tls/active.pem ]]; then
  cp "$tls/active.pem" "$tls/.rollback.new"
  mv -T "$tls/.rollback.new" "$tls/.rollback.pem"
else
  [[ -z $running ]] || die 'ابتدا مهاجرت تنظیمات TLS را با update.sh انجام دهید'
  touch "$tls/.first-tls"
fi
trap 'rollback' EXIT
trap 'exit 1' HUP INT TERM
mv -T "$tls/.candidate.pem" "$tls/active.pem"
if [[ $running ]]; then
  dc exec -T nginx nginx -t
  dc exec -T nginx nginx -s reload
  for host in "$MATRIX" "$WEB"; do
    served=
    for ((i=0; i<10; i++)); do
      if served=$(timeout 5 openssl s_client -connect "127.0.0.1:$PORT" -servername "$host" \
          -verify_hostname "$host" -verify_return_error </dev/null 2>/dev/null |
          openssl x509 -noout -fingerprint -sha256 2>/dev/null) && [[ $served == "$expected" ]]; then
        break
      fi
      served=
      sleep 1
    done
    [[ $served == "$expected" ]] || die 'گواهی جدید از پراکسی دریافت نشد'
  done
fi
if [[ -f $tls/.rollback.pem ]]; then mv -T "$tls/.rollback.pem" "$tls/previous.pem"; fi
rm -f "$tls/.first-tls"
trap - EXIT HUP INT TERM
