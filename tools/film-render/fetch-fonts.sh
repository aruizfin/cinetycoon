#!/usr/bin/env bash
# film-render/fetch-fonts: downloads the open fonts render.mjs draws the
# films' lettering with (the ones Roblox's Enum.Font uses, or the nearest
# open font) from the Google Fonts repository, into $FILM_FONTS (default
# /tmp/film-render-fonts). Run once per machine:
#   bash tools/film-render/fetch-fonts.sh
set -euo pipefail
dir="${FILM_FONTS:-/tmp/film-render-fonts}"
base="https://raw.githubusercontent.com/google/fonts/main"
mkdir -p "$dir"
# name in render.mjs's FONT_FILES -> path in google/fonts
while read -r name path; do
	[ -z "$name" ] && continue
	if [ ! -s "$dir/$name.ttf" ]; then
		curl -sSfL --retry 3 -o "$dir/$name.ttf" "$base/$path"
	fi
	echo "$name.ttf"
done <<'LIST'
Fredoka ofl/fredoka/Fredoka%5Bwdth,wght%5D.ttf
Bangers ofl/bangers/Bangers-Regular.ttf
Creepster ofl/creepster/Creepster-Regular.ttf
LuckiestGuy apache/luckiestguy/LuckiestGuy-Regular.ttf
Kalam ofl/kalam/Kalam-Regular.ttf
Michroma ofl/michroma/Michroma-Regular.ttf
Oswald ofl/oswald/Oswald%5Bwght%5D.ttf
Montserrat ofl/montserrat/Montserrat%5Bwght%5D.ttf
Balthazar ofl/balthazar/Balthazar-Regular.ttf
PressStart2P ofl/pressstart2p/PressStart2P-Regular.ttf
PermanentMarker apache/permanentmarker/PermanentMarker-Regular.ttf
SpecialElite apache/specialelite/SpecialElite-Regular.ttf
Fondamento ofl/fondamento/Fondamento-Regular.ttf
GrenzeGotisch ofl/grenzegotisch/GrenzeGotisch%5Bwght%5D.ttf
DenkOne ofl/denkone/DenkOne-Regular.ttf
PatrickHand ofl/patrickhand/PatrickHand-Regular.ttf
AmaticSC ofl/amaticsc/AmaticSC-Regular.ttf
IndieFlower ofl/indieflower/IndieFlower-Regular.ttf
LIST
