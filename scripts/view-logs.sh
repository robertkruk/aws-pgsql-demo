#!/bin/bash
set -e

# Colors for better visual appeal
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
NC='\033[0m' # No Color

MINUTES_AGO=${1:-30}
CLUSTER_NAME=$(aws cloudformation describe-stack-resources --stack-name PostgreSQLDemoStack --query 'StackResources[?ResourceType==`AWS::RDS::DBCluster`].PhysicalResourceId' --output text)
START_TIME=$(date -v-${MINUTES_AGO}M +%s)000

# Header
echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
echo -e "${WHITE}                    📊 DATABASE AUDIT TRAIL 📊                   ${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
echo -e "${YELLOW}🕒 Time Range: Last $MINUTES_AGO minutes${NC}"
echo -e "${BLUE}🗄️  Database: $CLUSTER_NAME${NC}"
echo -e "${CYAN}───────────────────────────────────────────────────────────────${NC}"
echo

echo -e "${WHITE}User Activity Summary:${NC}"
echo

# Get and process audit logs
aws logs filter-log-events \
  --log-group-name "/aws/rds/cluster/$CLUSTER_NAME/postgresql" \
  --start-time $START_TIME \
  --filter-pattern "AUDIT" \
  --query 'events[*].[timestamp,message]' \
  --output text | while IFS=$'\t' read -r timestamp message; do
    
    # Skip empty lines
    [[ -z "$timestamp" || -z "$message" ]] && continue
    
    # Extract user from log format
    user=$(echo "$message" | grep -o '[^:]*@[^:]*' | cut -d'@' -f1 | head -1)
    
    # Only show activities from actual users (not system users)
    [[ "$user" != "engineer1" && "$user" != "engineer2" && "$user" != "admin" && "$user" != "postgres" ]] && continue
    
    # Show postgres as admin for clarity
    [[ "$user" == "postgres" ]] && user="admin"
    
    # Convert timestamp
    readable_time=$(date -r $((timestamp/1000)) '+%H:%M:%S' 2>/dev/null || echo "--:--:--")
    
    # Extract operation and SQL
    operation=$(echo "$message" | sed -n 's/.*AUDIT: [^,]*,[^,]*,[^,]*,\([^,]*\),.*/\1/p')
    sql_statement=$(echo "$message" | sed -n 's/.*AUDIT: [^,]*,[^,]*,[^,]*,[^,]*,[^,]*,[^,]*,[^,]*,\([^,]*\),.*/\1/p')
    
    # Skip action messages (they're just labels)
    [[ $sql_statement == *"as action"* ]] && continue
    
    # Format based on operation and SQL content
    if [[ "$operation" == "SESSION" ]]; then
        echo -e "${GREEN}🔗 [$readable_time] ${YELLOW}$user${NC} ${WHITE}connected to database${NC}"
    elif [[ "$operation" == "READ" ]]; then
        if [[ $sql_statement == *"employees_masked_view"* ]]; then
            echo -e "${BLUE}📖 [$readable_time] ${YELLOW}$user${NC} ${WHITE}viewed employee data${NC} ${MAGENTA}(masked)${NC}"
            echo -e "    ${CYAN}→ ${WHITE}$(echo "$sql_statement" | sed 's/"//' | cut -c1-70)${NC}"
        elif [[ $sql_statement == *"demo.employees"* && $sql_statement != *"masked"* ]]; then
            echo -e "${BLUE}📖 [$readable_time] ${YELLOW}$user${NC} ${WHITE}accessed employee table${NC} ${RED}(unmasked)${NC}"
            echo -e "    ${CYAN}→ ${WHITE}$(echo "$sql_statement" | sed 's/"//' | cut -c1-70)${NC}"
        elif [[ $sql_statement == *"information_schema"* ]]; then
            echo -e "${CYAN}📋 [$readable_time] ${YELLOW}$user${NC} ${WHITE}checked database schema${NC}"
            echo -e "    ${CYAN}→ ${WHITE}$(echo "$sql_statement" | sed 's/"//' | cut -c1-70)${NC}"
        elif [[ -n "$sql_statement" && "$sql_statement" != "<none>" ]]; then
            echo -e "${BLUE}📖 [$readable_time] ${YELLOW}$user${NC} ${WHITE}executed query${NC}"
            echo -e "    ${CYAN}→ ${WHITE}$(echo "$sql_statement" | sed 's/"//' | cut -c1-70)${NC}"
        fi
    elif [[ "$operation" == "WRITE" ]]; then
        if [[ $sql_statement == *"INSERT"* ]]; then
            echo -e "${RED}⚠️  [$readable_time] ${YELLOW}$user${NC} ${WHITE}attempted INSERT${NC} ${RED}(BLOCKED)${NC}"
            echo -e "    ${CYAN}→ ${WHITE}$(echo "$sql_statement" | sed 's/"//' | cut -c1-70)${NC}"
        elif [[ $sql_statement == *"UPDATE"* ]]; then
            echo -e "${RED}⚠️  [$readable_time] ${YELLOW}$user${NC} ${WHITE}attempted UPDATE${NC} ${RED}(BLOCKED)${NC}"
            echo -e "    ${CYAN}→ ${WHITE}$(echo "$sql_statement" | sed 's/"//' | cut -c1-70)${NC}"
        elif [[ $sql_statement == *"DELETE"* ]]; then
            echo -e "${RED}⚠️  [$readable_time] ${YELLOW}$user${NC} ${WHITE}attempted DELETE${NC} ${RED}(BLOCKED)${NC}"
            echo -e "    ${CYAN}→ ${WHITE}$(echo "$sql_statement" | sed 's/"//' | cut -c1-70)${NC}"
        fi
    fi
done | sort -k2 | uniq

echo
echo -e "${CYAN}───────────────────────────────────────────────────────────────${NC}"
echo -e "${WHITE}💡 Key: ${GREEN}🔗 Connect ${BLUE}📖 Read ${GREEN}➕ Insert ${YELLOW}✏️ Update ${RED}🗑️ Delete${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"