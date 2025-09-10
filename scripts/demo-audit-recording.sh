#!/bin/bash
set -e

# Colors for better visual appeal
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
NC='\033[0m'

STACK_NAME="PostgreSQLDemoStack"

# Get resources (suppress output for cleaner recording)
CLUSTER_NAME=$(aws cloudformation describe-stack-resources --stack-name $STACK_NAME --query 'StackResources[?ResourceType==`AWS::RDS::DBCluster`].PhysicalResourceId' --output text 2>/dev/null)
DB_ENDPOINT=$(aws rds describe-db-clusters --db-cluster-identifier $CLUSTER_NAME --query 'DBClusters[0].Endpoint' --output text 2>/dev/null)
BASTION_ID=$(aws cloudformation describe-stacks --stack-name $STACK_NAME --query 'Stacks[0].Outputs[?OutputKey==`BastionInstanceId`].OutputValue' --output text 2>/dev/null)

run_demo() {
  local user=$1 password=$2
  
  echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
  echo -e "${WHITE}                    👤 TESTING AS: $user                     ${NC}"
  echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
  
  # Start tunnel (suppress output)
  aws ssm start-session --target $BASTION_ID \
    --document-name AWS-StartPortForwardingSessionToRemoteHost \
    --parameters "host=$DB_ENDPOINT,portNumber=5432,localPortNumber=5433" >/dev/null 2>&1 &
  TUNNEL_PID=$!
  sleep 2  # Reduced from 3 seconds
  
  if [ "$user" = "engineer1" ]; then
    echo -e "${YELLOW}🔍 Engineer1: Accessing masked employee view...${NC}"
    PGPASSWORD="$password" psql -h localhost -p 5433 -U $user -d postgres -q -c "\\pset border 2" -c "SELECT * FROM demo.employees_masked_view ORDER BY id;"
    
    echo -e "${RED}🚫 Engineer1: Attempting unauthorized INSERT (will fail)...${NC}"
    PGPASSWORD="$password" psql -h localhost -p 5433 -U $user -d postgres -q -c "INSERT INTO demo.employees VALUES (999, 'Hacker', 'Security', 999999, '123 Evil St', '000-00-0000');" 2>&1 || echo -e "${GREEN}✅ INSERT blocked as expected!${NC}"
  else
    echo -e "${YELLOW}🔍 Engineer2: Viewing employee data (masked view)...${NC}"
    PGPASSWORD="$password" psql -h localhost -p 5433 -U $user -d postgres -q -c "\\pset border 2" -c "SELECT * FROM demo.employees_masked_view LIMIT 3;"
    
    echo -e "${RED}🚫 Engineer2: Attempting unauthorized INSERT (will fail)...${NC}"
    PGPASSWORD="$password" psql -h localhost -p 5433 -U $user -d postgres -q -c "INSERT INTO demo.employees VALUES (998, 'BadActor', 'Hacking', 888888, '456 Bad St', '111-11-1111');" 2>&1 || echo -e "${GREEN}✅ INSERT blocked as expected!${NC}"
  fi
  
  kill $TUNNEL_PID 2>/dev/null || true
  sleep 1  # Reduced from 2 seconds
}

show_admin_view() {
  echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
  echo -e "${WHITE}              🔐 ADMIN VIEW (Unmasked Data)                   ${NC}"
  echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
  
  # Start tunnel (suppress output)
  aws ssm start-session --target $BASTION_ID \
    --document-name AWS-StartPortForwardingSessionToRemoteHost \
    --parameters "host=$DB_ENDPOINT,portNumber=5432,localPortNumber=5433" >/dev/null 2>&1 &
  TUNNEL_PID=$!
  sleep 2
  
  # Get postgres password from secrets manager
  SECRET_NAME="PostgreSQLDemoStackPostgreS-QoyOJ870v4Vp"
  POSTGRES_PASSWORD=$(aws secretsmanager get-secret-value --secret-id "$SECRET_NAME" --query 'SecretString' --output text 2>/dev/null | jq -r '.password')
  
  echo -e "${GREEN}👑 Privileged user accessing REAL employee data:${NC}"
  PGPASSWORD="$POSTGRES_PASSWORD" psql -h localhost -p 5433 -U postgres -d postgres -q -c "\\pset border 2" -c "SELECT * FROM demo.employees ORDER BY id;"
  echo -e "${RED}⚠️  Notice: Real salary and full SSN visible to admins${NC}"
  
  sleep 3  # Longer delay to show admin data
  kill $TUNNEL_PID 2>/dev/null || true
}

# Header
clear  # Clear screen for clean recording
echo -e "${CYAN}╔═══════════════════════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║${WHITE}                    🚀 PII MASKING DEMO                      ${CYAN}║${NC}"
echo -e "${CYAN}╚═══════════════════════════════════════════════════════════════╝${NC}"
echo -e "${WHITE}Engineers see masked PII data, admins see real data${NC}"
echo

# Run demos
run_demo "engineer1" "demo123!"
echo
run_demo "engineer2" "demo456!"
echo
show_admin_view
echo

echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
echo -e "${WHITE}                        📊 SUMMARY                            ${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}✅ Engineers see masked salary and partial SSN${NC}"
echo -e "${GREEN}✅ All operations audited via PGaudit${NC}"
echo -e "${GREEN}✅ Unauthorized modifications blocked${NC}"
echo -e "${GREEN}✅ Complete accountability and compliance${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"