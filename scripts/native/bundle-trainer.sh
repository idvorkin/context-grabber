#!/bin/sh
# The card screen's stack and voice (the trainer's screen, shared from think-a-card-trainer): copies the private
# stack file into the bundle as deck.json, and with --voice the trainer's rendered clips (voice/cards,
# voice/positions for the drill said aloud, story 6000, and voice/spectators). Neither is in this public repository, ever; both come from Igor's Mac at build time.
#
#   bundle-trainer.sh <resources dir> [--voice]
#
# Sources: $THINK_A_CARD_DECK, else ~/gits/igor2/secrets/particle-stack.json; $THINK_A_CARD_VOICE, else
# ~/gits/think-a-card-trainer/voice. A missing stack is a warning, not a failed build: the card screen then says
# the build has no stack, with a copyable error. Missing clips mean the phone's own voice says the card.
set -eu

dest="$1"
deck="${THINK_A_CARD_DECK:-$HOME/gits/igor2/secrets/particle-stack.json}"
voice="${THINK_A_CARD_VOICE:-$HOME/gits/think-a-card-trainer/voice}"
mkdir -p "$dest"

# Only whether it is JSON at all; the deck's own decoder checks the rest at launch and says what is wrong.
if [ -f "$deck" ] && /usr/bin/python3 -c "import json,sys; json.load(open(sys.argv[1]))" "$deck" 2>/dev/null; then
  cp -f "$deck" "$dest/deck.json"
else
  rm -f "$dest/deck.json"
  echo "warning: no stack at $deck (set THINK_A_CARD_DECK); the card screen will say so"
fi

if [ "${2:-}" = "--voice" ]; then
  rm -rf "$dest/voice"
  if [ -d "$voice" ]; then
    mkdir -p "$dest/voice"
    if [ -d "$voice/cards" ]; then
      cp -Rf "$voice/cards" "$dest/voice/cards"
    else
      echo "warning: no card voice clips at $voice/cards (just voice-clips in think-a-card-trainer); the phone's voice will speak"
    fi
    if [ -d "$voice/spectators" ]; then
      cp -Rf "$voice/spectators" "$dest/voice/spectators"
    fi
    for clip in "$voice"/positions/*.m4a; do
      [ -f "$clip" ] || continue
      cp -Rf "$voice/positions" "$dest/voice/positions"
      break
    done
    if [ ! -d "$dest/voice/positions" ]; then
      echo "warning: no position clips at $voice/positions (just voice-clips in think-a-card-trainer); the drill's voice will say positions in the phone's voice"
    fi
  else
    echo "warning: no voice clips at $voice (just voice-clips in think-a-card-trainer); the phone's voice will speak"
  fi
fi
