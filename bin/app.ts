#!/usr/bin/env node
import * as cdk from 'aws-cdk-lib';
import { PostgreSQLDemoStack } from '../lib/postgresql-demo-stack';

const app = new cdk.App();
new PostgreSQLDemoStack(app, 'PostgreSQLDemoStack', {
  env: { 
    account: process.env.CDK_DEFAULT_ACCOUNT, 
    region: 'ap-southeast-2'
  },
});