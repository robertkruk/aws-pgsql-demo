#!/bin/bash
set -e

STACK_NAME="PostgreSQLDemoStack"

# Get resources
CLUSTER_NAME=$(aws cloudformation describe-stack-resources --stack-name $STACK_NAME --query 'StackResources[?ResourceType==`AWS::RDS::DBCluster`].PhysicalResourceId' --output text)
BASTION_ID=$(aws cloudformation describe-stacks --stack-name $STACK_NAME --query 'Stacks[0].Outputs[?OutputKey==`BastionInstanceId`].OutputValue' --output text)
SECRET_NAME=$(aws secretsmanager list-secrets --query 'SecretList[?contains(Name, `PostgreSQLDemoStack`)].Name' --output text)

# Get credentials
CREDS=$(aws secretsmanager get-secret-value --secret-id "$SECRET_NAME" --query 'SecretString' --output text)
DB_HOST=$(echo $CREDS | jq -r '.host')
DB_USER=$(echo $CREDS | jq -r '.username')
DB_PASS=$(echo $CREDS | jq -r '.password')

echo "🚀 Initializing database..."

# Setup tunnel and run SQL
aws ssm start-session --target $BASTION_ID \
  --document-name AWS-StartPortForwardingSessionToRemoteHost \
  --parameters "host=$DB_HOST,portNumber=5432,localPortNumber=5433" &
TUNNEL_PID=$!
sleep 5

PGPASSWORD="$DB_PASS" psql -h localhost -p 5433 -U $DB_USER -d postgres -f lib/init-data.sql
kill $TUNNEL_PID 2>/dev/null || true

echo "✅ Setup complete! Run: ./scripts/demo-audit.sh"