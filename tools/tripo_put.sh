#!/bin/bash
# tripo_put.sh <name> <grant id> <X-Amz-Date time, e.g. 164022> <signature> [day, default today UTC]
# uploads blender/tripo/input/<name>.png to a Tripo upload grant (all grant links differ only in these parts)
cd "$(dirname "$0")/.."; U=2814749767394221; D="${5:-$(date -u +%Y%m%d)}"
curl -sS -o /dev/null -w "$1 %{http_code}\n" -X PUT -T "blender/tripo/input/$1.png" -H 'Content-Type: image/png' -H 'If-None-Match: *' -H "X-Amz-Meta-Owner-User-Id: $U" \
 "https://tripo-data.s3.us-west-2.amazonaws.com/creation/up/img/$U/${D:2}/$2/in.png?X-Amz-Algorithm=AWS4-HMAC-SHA256&X-Amz-Credential=${TRIPO_KEY_ID:?take it from X-Amz-Credential of the upload link}%2F$D%2Fus-west-2%2Fs3%2Faws4_request&X-Amz-Date=${D}T$3Z&X-Amz-Expires=900&X-Amz-SignedHeaders=content-length%3Bcontent-type%3Bhost%3Bif-none-match%3Bx-amz-meta-owner-user-id&x-id=PutObject&X-Amz-Signature=$4"
