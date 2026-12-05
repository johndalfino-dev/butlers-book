#!/bin/bash
# Builds the web preview into /home/user/preview, ready to publish.
set -e
export PATH=/home/user/sdk/flutter/bin:$PATH
cd /home/user/butlers-book
flutter build web --release --no-web-resources-cdn >/dev/null 2>&1
rm -rf /home/user/preview && cp -r build/web /home/user/preview && cd /home/user/preview
find . -name "*.symbols" -delete
rm -f flutter_service_worker.js flutter.js.map .last_build_id assets/AssetManifest.bin assets/NOTICES
find . -name "*.frag" -delete
rm -rf assets/packages/flutter_local_notifications_web icons/Icon-maskable-*
sed -i 's#<base href="/">##; s#<title>butlers_book</title>#<title>Butler'"'"'s Book preview</title>#' index.html
python3 -I - <<'PY'
import re
p='flutter_bootstrap.js'; s=open(p).read()
s=re.sub(r'_flutter\.loader\.load\(\{.*?\}\);\s*$','_flutter.loader.load();\n',s,flags=re.S)
open(p,'w').write(s)
PY
echo "built: $(find . -type f | wc -l) files, $(du -sh . | cut -f1)"
