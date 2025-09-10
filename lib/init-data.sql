-- Enable PGAudit extension
CREATE EXTENSION IF NOT EXISTS pgaudit;

-- Create demo schema
CREATE SCHEMA IF NOT EXISTS demo;

-- Create sample table with mock data including PII
CREATE TABLE demo.employees (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100),
    department VARCHAR(50),
    salary DECIMAL(10,2),
    address VARCHAR(200),
    ssn VARCHAR(11)
);

INSERT INTO demo.employees (name, department, salary, address, ssn) VALUES
('John Smith', 'Engineering', 85000.00, '123 Main St, Seattle, WA 98101', '123-45-6789'),
('Jane Doe', 'Marketing', 72000.00, '456 Oak Ave, Portland, OR 97201', '234-56-7890'),
('Bob Johnson', 'Engineering', 92000.00, '789 Pine Rd, San Francisco, CA 94102', '345-67-8901'),
('Alice Brown', 'HR', 68000.00, '321 Elm St, Denver, CO 80202', '456-78-9012'),
('Mike Wilson', 'Engineering', 78000.00, '654 Cedar Ln, Austin, TX 73301', '567-89-0123'),
('Sarah Davis', 'Finance', 82000.00, '987 Birch Dr, Boston, MA 02101', '678-90-1234'),
('Tom Anderson', 'Marketing', 75000.00, '147 Maple Ave, Chicago, IL 60601', '789-01-2345'),
('Lisa Garcia', 'Engineering', 95000.00, '258 Spruce St, Miami, FL 33101', '890-12-3456');

-- Create demo users
CREATE USER engineer1 WITH PASSWORD 'demo123!';
CREATE USER engineer2 WITH PASSWORD 'demo456!';

-- Create breakglass administrator (EMERGENCY USE ONLY)
-- WARNING: This account has full database privileges and should only be used for emergency access
CREATE USER admin WITH PASSWORD 'Emergency2024!' SUPERUSER;

-- Create masked view for engineers (PII protection)
CREATE VIEW demo.employees_masked_view AS
SELECT 
    id, name, department,
    CASE WHEN current_user IN ('engineer1', 'engineer2') 
         THEN '***MASKED***' ELSE salary::text END as salary,
    address,
    CASE WHEN current_user IN ('engineer1', 'engineer2') 
         THEN 'XXX-XX-' || RIGHT(ssn, 4) ELSE ssn END as ssn
FROM demo.employees;

-- Grant read-only access to engineers
GRANT CONNECT ON DATABASE postgres TO engineer1, engineer2;
GRANT USAGE ON SCHEMA demo TO engineer1, engineer2;
-- Engineers access masked view instead of raw table
REVOKE SELECT ON demo.employees FROM engineer1, engineer2;
GRANT SELECT ON demo.employees_masked_view TO engineer1, engineer2;