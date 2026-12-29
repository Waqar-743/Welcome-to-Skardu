set -e
cd /content
if [ ! -x blender/blender ]; then
  curl -sSfL https://download.blender.org/release/Blender4.5/blender-4.5.3-linux-x64.tar.xz -o b.tar.xz
  tar xf b.tar.xz
  mv blender-4.5.3-linux-x64 blender
  apt-get -qq install -y fonts-dejavu-core libxi6 libxkbcommon0 libsm6 libgl1 libegl1 libxrender1 libxfixes3 >/dev/null
fi
blender/4.5/python/bin/python3.11 -m ensurepip
blender/4.5/python/bin/python3.11 -m pip install -q Pillow
blender/blender -v | head
nvidia-smi -L
