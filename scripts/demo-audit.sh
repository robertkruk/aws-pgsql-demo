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

STACK_NAME="PostgreSQLDemoStack"

# Get resources
CLUSTER_NAME=$(aws cloudformation describe-stack-resources --stack-name $STACK_NAME --query 'StackResources[?ResourceType==`AWS::RDS::DBCluster`].PhysicalResourceId' --output text)
DB_ENDPOINT=$(aws rds describe-db-clusters --db-cluster-identifier $CLUSTER_NAME --query 'DBClusters[0].Endpoint' --output text)
BASTION_ID=$(aws cloudformation describe-stacks --stack-name $STACK_NAME --query 'Stacks[0].Outputs[?OutputKey==`BastionInstanceId`].OutputValue' --output text)

run_demo() {
  local user=$1 password=$2
  
  echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
  echo -e "${WHITE}                    👤 TESTING AS: $user                     ${NC}"
  echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
  
  aws ssm start-session --target $BASTION_ID \
    --document-name AWS-StartPortForwardingSessionToRemoteHost \
    --parameters "host=$DB_ENDPOINT,portNumber=5432,localPortNumber=5433" &
  TUNNEL_PID=$!
  sleep 3
  
  if [ "$user" = "engineer1" ]; then
    echo -e "${YELLOW}🔍 Engineer1: Accessing masked employee view...${NC}"
    echo
    PGPASSWORD="$password" psql -h localhost -p 5433 -U $user -d postgres -c "\\pset border 2" -c "SELECT * FROM demo.employees_masked_view ORDER BY id;"
    echo
    echo -e "${BLUE}📊 Engineer1: Attempting salary analysis (will see masked data)...${NC}"
    echo
    PGPASSWORD="$password" psql -h localhost -p 5433 -U $user -d postgres -c "\\pset border 2" -c "SELECT department, COUNT(*) as employee_count, salary FROM demo.employees_masked_view GROUP BY department, salary ORDER BY department;"
    echo
    echo -e "${RED}🚫 Engineer1: Attempting unauthorized INSERT (will fail)...${NC}"
    echo
    PGPASSWORD="$password" psql -h localhost -p 5433 -U $user -d postgres -c "INSERT INTO demo.employees VALUES (999, 'Hacker', 'Security', 999999, '123 Evil St', '000-00-0000');" 2>&1 || echo -e "${GREEN}✅ INSERT blocked as expected!${NC}"
  else
    echo -e "${YELLOW}🔍 Engineer2: Viewing employee data (masked view)...${NC}"
    echo
    PGPASSWORD="$password" psql -h localhost -p 5433 -U $user -d postgres -c "\\pset border 2" -c "SELECT * FROM demo.employees_masked_view LIMIT 3;"
    echo
    echo -e "${BLUE}📋 Engineer2: Checking department information...${NC}"
    echo
    PGPASSWORD="$password" psql -h localhost -p 5433 -U $user -d postgres -c "\\pset border 2" -c "SELECT DISTINCT department FROM demo.employees_masked_view;"
    echo
    echo -e "${RED}🚫 Engineer2: Attempting unauthorized INSERT (will fail)...${NC}"
    echo
    PGPASSWORD="$password" psql -h localhost -p 5433 -U $user -d postgres -c "INSERT INTO demo.employees VALUES (998, 'BadActor', 'Hacking', 888888, '456 Bad St', '111-11-1111');" 2>&1 || echo -e "${GREEN}✅ INSERT blocked as expected!${NC}"
  fi
  
  kill $TUNNEL_PID 2>/dev/null || true
  sleep 2
}

show_admin_view() {
  echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
  echo -e "${WHITE}              🔐 ADMIN VIEW (Unmasked Data)                   ${NC}"
  echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
  
  aws ssm start-session --target $BASTION_ID \
    --document-name AWS-StartPortForwardingSessionToRemoteHost \
    --parameters "host=$DB_ENDPOINT,portNumber=5432,localPortNumber=5433" &
  TUNNEL_PID=$!
  sleep 3
  
  # Get postgres password from secrets manager
  SECRET_NAME="PostgreSQLDemoStackPostgreS-QoyOJ870v4Vp"
  POSTGRES_PASSWORD=$(aws secretsmanager get-secret-value --secret-id "$SECRET_NAME" --query 'SecretString' --output text | jq -r '.password')
  
  echo -e "${GREEN}👑 Privileged user accessing REAL employee data (uncensored):${NC}"
  echo
  PGPASSWORD="$POSTGRES_PASSWORD" psql -h localhost -p 5433 -U postgres -d postgres -c "\\pset border 2" -c "SELECT * FROM demo.employees ORDER BY id;"
  echo
  echo -e "${RED}⚠️  Notice: Real salary and full SSN data visible to privileged users${NC}"
  
  kill $TUNNEL_PID 2>/dev/null || true
  sleep 1
}

# Header
echo -e "${CYAN}╔═══════════════════════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║${WHITE}                    🚀 PII MASKING DEMO                      ${CYAN}║${NC}"
echo -e "${CYAN}╚═══════════════════════════════════════════════════════════════╝${NC}"
echo
echo -e "${WHITE}This demo shows how engineers see masked PII data while${NC}"
echo -e "${WHITE}admins can access the real data for legitimate purposes.${NC}"
echo

# Run engineer demos
run_demo "engineer1" "demo123!"
echo
run_demo "engineer2" "demo456!"
echo

# Show admin view for comparison
show_admin_view
echo

echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
echo -e "${WHITE}                        📊 SUMMARY                            ${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}✅ Engineers see masked salary and partial SSN${NC}"
echo -e "${GREEN}✅ All database operations are audited${NC}"
echo -e "${GREEN}✅ Unauthorized modifications are blocked${NC}"
echo -e "${GREEN}✅ Complete accountability: Who accessed what data and when${NC}"
echo
echo -e "${YELLOW}💡 Next: Run './scripts/view-logs.sh 10' to see the audit trail${NC}"
echo -e "${CYAN}═══════════════════════════════════════════════════════════════${NC}"