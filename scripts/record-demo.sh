#!/bin/bash
set -e

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

echo -e "${CYAN}🎬 Recording AWS PostgreSQL Demo for Showcase${NC}"
echo

# Check dependencies
check_deps() {
    if ! command -v asciinema &> /dev/null; then
        echo -e "${YELLOW}Installing asciinema...${NC}"
        brew install asciinema
    fi
    
    if ! command -v agg &> /dev/null; then
        echo -e "${YELLOW}Installing agg (asciinema gif generator)...${NC}"
        brew install agg
    fi
}

# Record the demo
record_demo() {
    local output_file="demo-recording.cast"
    
    echo -e "${GREEN}🔴 Starting recording...${NC}"
    echo -e "${YELLOW}Press Ctrl+C when demo is complete${NC}"
    echo
    
    # Record with asciinema
    asciinema rec "$output_file" \
        --title "AWS PostgreSQL PII Masking Demo" \
        --command "./scripts/demo-audit.sh" \
        --overwrite
    
    echo -e "${GREEN}✅ Recording saved to $output_file${NC}"
    return 0
}

# Convert to GIF
convert_to_gif() {
    local cast_file="demo-recording.cast"
    local gif_file="docs/demo.gif"
    
    if [ ! -f "$cast_file" ]; then
        echo -e "${YELLOW}No recording found. Run recording first.${NC}"
        return 1
    fi
    
    echo -e "${GREEN}🎨 Converting to GIF...${NC}"
    
    # Create docs directory if it doesn't exist
    mkdir -p docs
    
    # Convert with optimized settings for web
    agg "$cast_file" "$gif_file" \
        --cols 120 \
        --rows 30 \
        --speed 1.5 \
        --font-size 14 \
        --theme monokai
    
    echo -e "${GREEN}✅ GIF created: $gif_file${NC}"
    echo -e "${CYAN}📏 File size: $(du -h "$gif_file" | cut -f1)${NC}"
}

# Main menu
case "${1:-menu}" in
    "record")
        check_deps
        record_demo
        ;;
    "convert")
        convert_to_gif
        ;;
    "all")
        check_deps
        record_demo
        convert_to_gif
        ;;
    *)
        echo "Usage: $0 [record|convert|all]"
        echo
        echo "Commands:"
        echo "  record  - Record the demo to .cast file"
        echo "  convert - Convert existing .cast to GIF"
        echo "  all     - Record and convert in one step"
        echo
        echo "Example: $0 all"
        ;;
esac