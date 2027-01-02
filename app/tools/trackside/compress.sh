# Run on a Colab session beside the raw GLB files: simplify the near people, then quantise and meshopt-compress everything.
set -e
command -v node >/dev/null && node -e 'process.exit(process.versions.node.split(".")[0] >= 20 ? 0 : 1)' || { mkdir -p /content/node; curl -sSfL https://nodejs.org/dist/v22.14.0/node-v22.14.0-linux-x64.tar.xz | tar xJ --strip-components=1 -C /content/node; export PATH=/content/node/bin:$PATH; }
npm i -s --no-audit --no-fund @gltf-transform/cli@4 >/dev/null 2>&1
G=./node_modules/.bin/gltf-transform
$G weld people_near.glb a.glb >/dev/null; $G simplify a.glb b.glb --ratio 0.55 --error 0.02 >/dev/null; $G meshopt b.glb people_near.out.glb --level medium >/dev/null
$G weld people_mid.glb a.glb >/dev/null; $G meshopt a.glb people_mid.out.glb --level medium >/dev/null
$G weld lorry.glb a.glb >/dev/null; $G simplify a.glb b.glb --ratio 0.4 --error 0.004 >/dev/null; $G meshopt b.glb lorry.out.glb --level medium >/dev/null
$G weld commuter.glb a.glb >/dev/null; $G simplify a.glb b.glb --ratio 0.14 --error 0.03 >/dev/null; $G meshopt b.glb commuter.out.glb --level medium >/dev/null
for f in *.out.glb; do $G inspect $f 2>/dev/null | grep -A14 MESHES | head -14; ls -l $f; done
