#!/bin/bash
set -e

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

echo -e "${CYAN}🎬 Direct GIF Recording Setup${NC}"

# Install ttygif if not present
if ! command -v ttygif &> /dev/null; then
    echo -e "${YELLOW}Installing ttygif...${NC}"
    brew install ttygif
fi

# Create docs directory
mkdir -p docs

echo -e "${GREEN}🔴 Starting GIF recording...${NC}"
echo -e "${YELLOW}1. Run: ttyrec demo-session${NC}"
echo -e "${YELLOW}2. Execute: ./scripts/demo-audit.sh${NC}"
echo -e "${YELLOW}3. Press Ctrl+D to stop recording${NC}"
echo -e "${YELLOW}4. Convert: ttygif demo-session${NC}"
echo

# Instructions for manual recording
cat << 'EOF'
Manual steps:
1. ttyrec demo-session
2. ./scripts/demo-audit.sh
3. [Ctrl+D to stop]
4. ttygif demo-session
5. mv tty.gif docs/demo.gif

Or use the automated version below...
EOF

echo
echo -e "${CYAN}Press Enter to start automated recording...${NC}"
read

# Automated recording
ttyrec demo-session &
TTYREC_PID=$!
sleep 1

# Run the demo
./scripts/demo-audit.sh

# Stop recording
kill $TTYREC_PID 2>/dev/null || true
sleep 1

# Convert to GIF
ttygif demo-session
mv tty.gif docs/demo.gif

# Cleanup
rm -f demo-session

echo -e "${GREEN}✅ GIF created: docs/demo.gif${NC}"
echo -e "${CYAN}📏 File size: $(du -h docs/demo.gif | cut -f1)${NC}"