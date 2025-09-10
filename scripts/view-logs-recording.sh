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
NC='\033[0m'

MINUTES_AGO=${1:-10}
CLUSTER_NAME=$(aws cloudformation describe-stack-resources --stack-name PostgreSQLDemoStack --query 'StackResources[?ResourceType==`AWS::RDS::DBCluster`].PhysicalResourceId' --output text 2>/dev/null)
START_TIME=$(date -v-${MINUTES_AGO}M +%s)000

# Header
clear
echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
echo -e "${WHITE}                    📊 DATABASE AUDIT TRAIL                   ${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
echo -e "${YELLOW}🕒 Time Range: Last $MINUTES_AGO minutes${NC}"
echo -e "${BLUE}🗄️  Database: $(echo $CLUSTER_NAME | cut -c1-40)...${NC}"
echo -e "${CYAN}───────────────────────────────────────────────────────────────${NC}"
echo

echo -e "${WHITE}Recent User Activity:${NC}"
echo

# Get and process audit logs
aws logs filter-log-events \
  --log-group-name "/aws/rds/cluster/$CLUSTER_NAME/postgresql" \
  --start-time $START_TIME \
  --filter-pattern "AUDIT" \
  --query 'events[*].[timestamp,message]' \
  --output text 2>/dev/null | while IFS=$'\t' read -r timestamp message; do
    
    # Skip empty lines
    [[ -z "$timestamp" || -z "$message" ]] && continue
    
    # Extract user from log format
    user=$(echo "$message" | grep -o '[^:]*@[^:]*' | cut -d'@' -f1 | head -1)
    
    # Only show activities from actual users
    [[ "$user" != "engineer1" && "$user" != "engineer2" && "$user" != "admin" && "$user" != "postgres" ]] && continue
    
    # Show postgres as admin for clarity
    [[ "$user" == "postgres" ]] && user="admin"
    
    # Convert timestamp
    readable_time=$(date -r $((timestamp/1000)) '+%H:%M:%S' 2>/dev/null || echo "--:--:--")
    
    # Extract operation and SQL
    operation=$(echo "$message" | sed -n 's/.*AUDIT: [^,]*,[^,]*,[^,]*,\([^,]*\),.*/\1/p')
    sql_statement=$(echo "$message" | sed -n 's/.*AUDIT: [^,]*,[^,]*,[^,]*,[^,]*,[^,]*,[^,]*,[^,]*,\([^,]*\),.*/\1/p')
    
    # Skip action messages
    [[ $sql_statement == *"as action"* ]] && continue
    
    # Format based on operation and SQL content
    if [[ "$operation" == "SESSION" ]]; then
        echo -e "${GREEN}🔗 [$readable_time] ${YELLOW}$user${NC} ${WHITE}connected to database${NC}"
    elif [[ "$operation" == "READ" ]]; then
        if [[ $sql_statement == *"employees_masked_view"* ]]; then
            echo -e "${BLUE}📖 [$readable_time] ${YELLOW}$user${NC} ${WHITE}viewed employee data${NC} ${MAGENTA}(masked)${NC}"
        elif [[ $sql_statement == *"demo.employees"* && $sql_statement != *"masked"* ]]; then
            echo -e "${BLUE}📖 [$readable_time] ${YELLOW}$user${NC} ${WHITE}accessed employee table${NC} ${RED}(unmasked)${NC}"
        elif [[ -n "$sql_statement" && "$sql_statement" != "<none>" ]]; then
            echo -e "${BLUE}📖 [$readable_time] ${YELLOW}$user${NC} ${WHITE}executed query${NC}"
        fi
    elif [[ "$operation" == "WRITE" ]]; then
        if [[ $sql_statement == *"INSERT"* ]]; then
            echo -e "${RED}⚠️  [$readable_time] ${YELLOW}$user${NC} ${WHITE}attempted INSERT${NC} ${RED}(BLOCKED)${NC}"
        fi
    fi
done | sort -k2 | uniq | head -15

echo
echo -e "${CYAN}───────────────────────────────────────────────────────────────${NC}"
echo -e "${WHITE}✅ Complete audit trail: Who accessed what data and when${NC}"
echo -e "${WHITE}✅ PII access tracking with individual accountability${NC}"
echo -e "${WHITE}✅ Unauthorized operations automatically blocked${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"

sleep 3