import * as cdk from 'aws-cdk-lib';
import * as rds from 'aws-cdk-lib/aws-rds';
import * as ec2 from 'aws-cdk-lib/aws-ec2';
import * as logs from 'aws-cdk-lib/aws-logs';
import * as iam from 'aws-cdk-lib/aws-iam';
import { Construct, IConstruct } from 'constructs';
import { IAspect, Aspects } from 'aws-cdk-lib';

export class PostgreSQLDemoStack extends cdk.Stack {
  constructor(scope: Construct, id: string, props?: cdk.StackProps) {
    super(scope, id, props);

    const vpc = new ec2.Vpc(this, 'DemoVPC', {
      maxAzs: 2,
      subnetConfiguration: [
        {
          cidrMask: 24,
          name: 'Public',
          subnetType: ec2.SubnetType.PUBLIC,
        },
        {
          cidrMask: 24,
          name: 'Private',
          subnetType: ec2.SubnetType.PRIVATE_WITH_EGRESS,
        }
      ]
    });

    const parameterGroup = new rds.ParameterGroup(this, 'PGParameterGroup', {
      engine: rds.DatabaseClusterEngine.auroraPostgres({
        version: rds.AuroraPostgresEngineVersion.VER_15_4
      }),
      parameters: {
        'shared_preload_libraries': 'pgaudit',
        'pgaudit.log': 'all',
        'pgaudit.log_catalog': 'off',
        'pgaudit.log_parameter': 'on',
        'pgaudit.log_statement_once': 'off',
        'log_statement': 'all',
        'log_min_duration_statement': '0'
      }
    });

    const cluster = new rds.DatabaseCluster(this, 'PostgreSQLCluster', {
      engine: rds.DatabaseClusterEngine.auroraPostgres({
        version: rds.AuroraPostgresEngineVersion.VER_15_4
      }),
      credentials: rds.Credentials.fromGeneratedSecret('postgres'),
      vpc,
      vpcSubnets: {
        subnetType: ec2.SubnetType.PRIVATE_WITH_EGRESS
      },
      parameterGroup,
      serverlessV2MinCapacity: 0.5,
      serverlessV2MaxCapacity: 1,
      writer: rds.ClusterInstance.serverlessV2('writer'),
      cloudwatchLogsExports: ['postgresql'],
      cloudwatchLogsRetention: logs.RetentionDays.ONE_DAY,
      deletionProtection: false,
      removalPolicy: cdk.RemovalPolicy.DESTROY
    });

    // Ensure all log groups are deleted on stack destruction
    cluster.node.findAll().forEach(child => {
      if (child instanceof logs.LogGroup) {
        child.applyRemovalPolicy(cdk.RemovalPolicy.DESTROY);
      }
    });

    // Bastion host for database access
    const bastionRole = new iam.Role(this, 'BastionRole', {
      assumedBy: new iam.ServicePrincipal('ec2.amazonaws.com'),
      managedPolicies: [
        iam.ManagedPolicy.fromAwsManagedPolicyName('AmazonSSMManagedInstanceCore')
      ]
    });

    const bastion = new ec2.Instance(this, 'BastionHost', {
      vpc,
      instanceType: ec2.InstanceType.of(ec2.InstanceClass.T3, ec2.InstanceSize.MICRO),
      machineImage: ec2.MachineImage.latestAmazonLinux2(),
      role: bastionRole,
      vpcSubnets: { subnetType: ec2.SubnetType.PUBLIC },
      userData: ec2.UserData.custom(`#!/bin/bash
yum update -y
yum install -y postgresql15 jq
`)
    });

    cluster.connections.allowFrom(bastion, ec2.Port.tcp(5432));

    new cdk.CfnOutput(this, 'BastionInstanceId', {
      value: bastion.instanceId,
      description: 'Bastion host instance ID for SSM connection'
    });

    // Apply DESTROY removal policy to all resources for demo cleanup
    Aspects.of(this).add(new class implements IAspect {
      visit(node: IConstruct): void {
        if (node instanceof cdk.CfnResource) {
          node.applyRemovalPolicy(cdk.RemovalPolicy.DESTROY);
        }
      }
    });

    cdk.Tags.of(this).add('Project', 'PostgreSQL-Demo');
    cdk.Tags.of(this).add('Environment', 'Demo');
  }
}