#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
npm install --no-save --ignore-scripts pg@8.16.3 esbuild@0.25.12
./node_modules/.bin/esbuild index.mjs --bundle --platform=node --target=node24 --format=esm --external:pg-native --minify --banner:js="import {createRequire} from 'node:module'; const require=createRequire(import.meta.url);" --outfile=dist/index.mjs
cd dist
node --input-type=module -e "import service from './index.mjs';if(typeof service.fetch!=='function')throw Error('Missing handler')"
zip -9 function.zip index.mjs
