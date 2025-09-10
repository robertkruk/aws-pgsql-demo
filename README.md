# AWS PostgreSQL Demo

## The Problem: "Who Accessed The Database?"

<div align="center">
  <img src="docs/spiderman.gif" alt="Who accessed the database?" width="400">
  <br>
  <em>When your database audit trail looks like this...</em>
</div>

This project demonstrates an AWS Aurora PostgreSQL Serverless database deployment with PGaudit logging that solves the critical question: **"Who accessed what data and when?"**

## Current State vs Recommended Solution

### Current State: The Problem
```
👨💻 engineer1      👨💻 engineer2
     \               /
      \             /
       \           /
        \         /
         \       /
          \     /
           \   /
            \ /
             v
            🗄️
        PostgreSQL
      (shared login)
```

**Issues:**
- Multiple engineers using shared database credentials
- No individual accountability for database actions
- Difficult to trace who accessed what PII data
- Security risk with shared passwords
- Compliance challenges for audit trails

### Recommended Solution: Individual Accountability
```
👨💻 engineer1     👨💻 engineer2
     |               |
     | (unique       | (unique
     |  login)       |  login)
     |               |
     v               v
   🔗 SSM         🔗 SSM
     |               |
     \               /
      \             /
       \           /
        \         /
         \       /
          \     /
           \   /
            \ /
             v
        🖥️ Bastion
             |
             v
    🔐 PGaudit & 
        🛡️ Masked
           View
             |
             v
            🗄️
        PostgreSQL
             |
             v
           📊
       CloudWatch
      (audit logs)
```

**Benefits:**
- ✅ Individual engineer accounts with unique credentials
- ✅ Complete audit trail of who accessed what data
- ✅ PGaudit captures all database operations
- ✅ CloudWatch integration for centralized logging
- ✅ Enhanced security and compliance posture
- ✅ Accountability for PII data access

### Key Recommendations

1. **Individual Database Accounts**: Each engineer gets their own PostgreSQL user account
2. **PGaudit Integration**: Comprehensive logging of all database operations
3. **CloudWatch Monitoring**: Centralized audit log analysis and alerting
4. **Read-Only Access**: Engineers have read-only database permissions to prevent accidental data modification
5. **Secure Access**: SSM Session Manager eliminates need for direct database exposure
6. **PII Data Protection**: Mask sensitive data (salary, SSN) from internal engineers

### PII Data Protection (Options)

**Option 1: Views with Data Masking** (Implemented)
Create masked views that show placeholder values for sensitive data while allowing engineers to see partial information (e.g., last 4 digits of SSN) for identification purposes.
```sql
-- Create masked view for engineers
CREATE VIEW demo.employees_masked_view AS
SELECT 
    id, name, department,
    CASE WHEN current_user IN ('engineer1', 'engineer2') 
         THEN '***MASKED***' ELSE salary::text END as salary,
    address,
    CASE WHEN current_user IN ('engineer1', 'engineer2') 
         THEN 'XXX-XX-' || RIGHT(ssn, 4) ELSE ssn END as ssn
FROM demo.employees;

-- Engineers access masked view instead of raw table
REVOKE SELECT ON demo.employees FROM engineer1, engineer2;
GRANT SELECT ON demo.employees_masked_view TO engineer1, engineer2;
```

**What engineers see:**
```sql
-- Engineer query
SELECT * FROM demo.employees_masked_view;

-- Output for engineer1/engineer2:
 id |    name     | department |   salary    |      address       |    ssn     
----+-------------+------------+-------------+--------------------+------------
  1 | John Smith  | Engineering| ***MASKED***| 123 Main St       | XXX-XX-1234
  2 | Jane Doe    | Marketing  | ***MASKED***| 456 Oak Ave       | XXX-XX-5678
  3 | Bob Johnson | Sales      | ***MASKED***| 789 Pine Rd       | XXX-XX-9012
```

**Option 2: Column-Level Permissions** (PostgreSQL 15+ - Alternative)
Deny access to specific sensitive columns using native PostgreSQL permissions. Engineers get clear permission errors when attempting to access restricted data.

> **Note:** `SELECT *` queries fail, requiring selective queries which can be cumbersome to maintain.
```sql
-- Deny access to specific sensitive columns
REVOKE SELECT (salary, ssn) ON demo.employees FROM engineer1, engineer2;
```

**What engineers see:**
```sql
-- Engineer attempts SELECT *
SELECT * FROM demo.employees;
-- ERROR: permission denied for column "salary" of relation "employees"

-- Engineer uses selective query
SELECT id, name, department, address FROM demo.employees;

-- Output for engineer1/engineer2:
 id |    name     | department |      address       
----+-------------+------------+--------------------
  1 | John Smith  | Engineering| 123 Main St       
  2 | Jane Doe    | Marketing  | 456 Oak Ave       
  3 | Bob Johnson | Sales      | 789 Pine Rd       

-- Attempting to access restricted columns
SELECT salary FROM demo.employees;
-- ERROR: permission denied for column "salary" of relation "employees"
```

**Benefits:**
- ✅ Engineers can query employee data for legitimate business needs
- ✅ Sensitive PII (salary, SSN) is completely inaccessible
- ✅ Clear permission errors instead of confusing masked data
- ✅ All access attempts are logged via PGaudit
- ✅ Simple implementation with native PostgreSQL security

## Overview

The project creates:
- AWS Aurora PostgreSQL Serverless cluster with PGaudit enabled
- Read-only database users for engineers
- Demo users with appropriate permissions
- PGaudit logging to CloudWatch
- Proper resource tagging

### 🎬 Live Demo

<div align="center">
  <img src="docs/demo.gif" alt="PII Masking Demo" width="800">
  <br>
  <em>Watch the demo: Engineers see masked PII data while admins access real data</em>
</div>

### 📊 Audit Trail

<div align="center">
  <img src="docs/logs-demo.gif" alt="Database Audit Logs" width="800">
  <br>
  <em>Complete audit trail: Who accessed what data and when</em>
</div>

## Architecture

```mermaid
flowchart TB
    subgraph Users ["Individual Users"]
        E1["👨💻 engineer1"]
        E2["👨💻 engineer2"]
        ADM["👨💻 admin"]
    end
    
    subgraph AWS ["AWS Cloud"]
        subgraph VPC ["VPC"]
            subgraph Private ["Private Subnets"]
                subgraph DB ["Database Layer"]
                    APS["Aurora PostgreSQL Serverless<br/>🔐 PGaudit Enabled<br/>📖 Read-Only Users"]
                end
                
                subgraph Security ["Data Protection Layer"]
                    MASK["🛡️ Masked Views<br/>employees_masked_view"]
                    PERM["🔒 Column Permissions<br/>PII Restricted"]
                end
            end
            
            subgraph Public ["Public Subnets"]
                BH["Bastion Host<br/>🔗 Network Tunnel"]
            end
        end
        
        subgraph Services ["AWS Managed Services"]
            CW["📊 CloudWatch Logs<br/>Audit Trail"]
            SM["🔑 Secrets Manager<br/>DB Credentials"]
            SSM["🔗 Systems Manager<br/>Session Access"]
        end
    end
    
    subgraph Local ["Local Machine"]
        CLI["AWS CLI + psql<br/>📱 PostgreSQL Client"]
    end
    
    E1 --> CLI
    E2 --> CLI
    ADM --> CLI
    CLI -.->|"SSM Tunnel"| SSM
    SSM --> BH
    CLI -.->|"psql via tunnel"| BH
    BH --> Security
    Security --> APS
    APS --> CW
    APS --> SM
    
    classDef user fill:#e1f5fe,stroke:#01579b,stroke-width:2px
    classDef serverless fill:#ff9900,stroke:#232f3e,stroke-width:2px
    classDef replica fill:#146eb4,stroke:#232f3e,stroke-width:2px
    classDef service fill:#232f3e,stroke:#ff9900,stroke-width:2px
    classDef bastion fill:#ec7211,stroke:#232f3e,stroke-width:2px
    classDef security fill:#4caf50,stroke:#1b5e20,stroke-width:2px
    
    class E1,E2,ADM user
    class APS serverless
    class CW,SM,SSM service
    class BH bastion
    class MASK,PERM security
```

- **Primary Database**: Aurora PostgreSQL Serverless cluster with PGaudit
- **Read-Only Users**: Engineers have read-only database permissions
- **Bastion Host**: EC2 instance in public subnet providing network tunnel for database access
- **SSM Session Manager**: Secure shell access without SSH keys or open ports
- **Logging**: PGaudit logs streamed to CloudWatch
- **Users**: Demo users with read-only access
- **Security**: VPC isolation, security groups, and SSM-based access
- **Scaling**: Automatic scaling based on demand

## Features

- ✅ Aurora PostgreSQL Serverless with PGaudit extension
- ✅ Automatic scaling based on workload demand
- ✅ Read-only database users to prevent data modification
- ✅ Bastion host with SSM Session Manager for secure network tunneling
- ✅ CloudWatch integration for audit logs
- ✅ Demo users with restricted permissions
- ✅ Comprehensive resource tagging
- ✅ VPC security configuration with private database subnets
- ✅ Cost optimization through serverless architecture

## Prerequisites

- AWS CLI configured
- AWS CDK installed (`npm install -g aws-cdk`)
- Node.js 18+
- PostgreSQL client (`psql`) for demo connections
- `jq` for JSON parsing (`brew install jq`)
- Session Manager plugin for AWS CLI (`brew install session-manager-plugin`)
- Appropriate AWS permissions for RDS, VPC, CloudWatch, Secrets Manager, SSM, EC2

## Setup

### 1. Configure AWS Profile

```bash
# Configure AWS credentials
aws configure
# OR use a specific profile
aws configure --profile your-profile-name

# Set environment variable if using named profile
export AWS_PROFILE=your-profile-name
```

### 2. Bootstrap CDK (first time only)

```bash
# Bootstrap CDK in your account/region
npx cdk bootstrap
```

## Deployment

### Install Dependencies

```bash
# Install project dependencies
npm install
```

### CDK Commands

```bash
# Synthesize CloudFormation template
npx cdk synth

# List all stacks
npx cdk list

# Deploy the stack
npx cdk deploy

# Deploy with approval bypass
npx cdk deploy --require-approval never

# Destroy the stack (cleanup)
npx cdk destroy
```

## Configuration

- Database engine: Aurora PostgreSQL Serverless
- Scaling: Automatic based on CPU and connections
- PGaudit: Enabled for comprehensive auditing
- Read replica: Automatically provisioned
- CloudWatch: Audit logs retention configured
- Tags: Applied to all resources

## Demo Users

The project creates demo users with read-only access:
- `engineer1` (password: `demo123!`)
- `engineer2` (password: `demo456!`)
- `admin` (password: `Emergency2024!`) - Emergency use only

### Running the Demo

```bash
# Setup (run once)
./scripts/setup-demo.sh

# Run demo
./scripts/demo-audit.sh

# View logs
./scripts/view-logs.sh 30
```



## Scripts

- `setup-demo.sh` - Creates demo users, schema, and sample data via SSM tunnel
- `demo-audit.sh` - Connects as engineer users, runs queries, shows audit trail
- `view-logs.sh [minutes]` - Filters CloudWatch logs for AUDIT events (default: 30min)

## Security Architecture

- **Database**: Located in private subnets with no internet access
- **Bastion Host**: EC2 instance in public subnet providing secure network tunnel
- **Access Method**: SSM Session Manager eliminates need for SSH keys or open ports
- **Network Security**: Security groups restrict database access to bastion host only
- **Audit Trail**: All database operations logged via PGaudit to CloudWatch

## Monitoring

PGaudit logs are available in CloudWatch Logs:
- Log Group: `/aws/rds/cluster/{cluster-name}/postgresql`
- Current: `/aws/rds/cluster/postgresqldemostack-postgresqlcluster85db18b4-9nc0kmnq3kaw/postgresql`
- Filter Pattern: `AUDIT` for audit events
- Retention: 7 days