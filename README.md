# Project Bedrock - InnovateMart Production Deployment

Production deployment of Google's Online Boutique v0.10.7 on Amazon EKS using Terraform, Amazon ECR, ElastiCache Redis, AWS Load Balancer Controller, GitHub Actions OIDC, Prometheus and Grafana.

## Architecture

![Project Bedrock Architecture](architecture.png)

The solution consists of:

- **Network:** VPC 10.0.0.0/16 across us-east-1a and us-east-1b, with two public subnets, two private subnets, one NAT Gateway and an Internet Gateway.
- **Compute:** EKS cluster project-bedrock-cluster, Kubernetes 1.37, with three t3.medium Amazon Linux 2023 worker nodes in private subnets.
- **Application:** Eleven Online Boutique microservices in namespace online-boutique, deployed using Helm release onlineboutique.
- **Data:** Amazon ElastiCache for Redis, with its connection string held in AWS Secrets Manager as project-bedrock/cart-redis.
- **Images:** Eleven Linux/amd64 container images stored in Amazon ECR.
- **Traffic:** An internet-facing Application Load Balancer forwards traffic to the frontend Kubernetes Service.
- **Delivery:** GitHub Actions uses OpenID Connect to assume the bedrock-github-actions IAM role.
- **Monitoring:** Prometheus and Grafana run through kube-prometheus-stack release kps in namespace monitoring.

## Prerequisites

Install the following tools before deployment:

- Git
- Docker with Buildx support
- Terraform 1.11 or later
- AWS CLI v2
- kubectl
- Helm 3
- jq

Configure an AWS CLI profile with the required permissions in account 762633814653 and region us-east-1.

The Terraform S3 backend must exist before running Terraform:

- Bucket: bedrock-tfstate-altsoebar0260303
- State key: project-bedrock/terraform.tfstate
- Region: us-east-1
- Encryption and S3 lockfile enabled

The GitHub repository must be authorised to assume the bedrock-github-actions IAM role through OpenID Connect (OIDC). Configure a GitHub environment named production with a required reviewer.

Never commit AWS access keys, passwords, Terraform state files, saved plans, or secret values to the repository.

## Rehearsal on the AWS Emulator

Terraform supports a local AWS Emulator through the use_emulator variable. The rehearsal uses local Terraform state and must not connect to the production S3 backend.

Start the AWS Emulator before configuring the shell.
unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN AWS_PROFILE
export AWS_ENDPOINT_URL=https://127.0.0.1:9297
export AWS_SHARED_CREDENTIALS_FILE="$HOME/.aws/emulator/9297/emulator_credentials"
export AWS_CONFIG_FILE="$HOME/.aws/emulator/9297/config"
export AWS_CA_BUNDLE="$HOME/.aws/emulator/9297/ca.pem"
export AWS_REGION=us-east-1
export AWS_EC2_METADATA_DISABLED=true
export AWS_DISABLE_HOST_PREFIX_INJECTION=true
aws sts get-caller-identity
```
The emulator identity should show account 000000000000. Do not use the production AWS profile for this rehearsal.

The emulator identity should show AWS account 000000000000. Keep the rehearsal separate from the production AWS profile.

Create a temporary local backend override:

    cd ~/project-bedrock/terraform

    cat > emulator_override.tf <<'TF'
    terraform {
      backend "local" {
        path = "emulator.tfstate"
      }
    }
    TF

    export TF_DATA_DIR=.terraform-emulator
    terraform init
    terraform apply -auto-approve -var-file=emulator.tfvars -no-color | tee ../evidence/emulator-apply.txt
    terraform plan -var-file=emulator.tfvars -no-color | tee ../evidence/emulator-replan.txt

The rehearsal is successful when the apply evidence contains Apply complete! and the second plan contains No changes.

Remove the temporary override after the rehearsal. Do not commit emulator_override.tf, emulator state files, or the .terraform-emulator directory.

    rm -f emulator_override.tf
    unset TF_DATA_DIR

## Deploy

The production environment runs in AWS account 762633814653, region us-east-1.

Configure the production AWS CLI profile and verify the identity:

    export AWS_PROFILE=barakat-capstone-admin
    export AWS_DEFAULT_REGION=us-east-1
    export AWS_REGION=us-east-1
    aws sts get-caller-identity

Initialize and deploy Terraform:

    cd ~/project-bedrock/terraform
    terraform init
    terraform validate
    terraform plan
    terraform apply

Configure kubectl:

    aws eks update-kubeconfig --name project-bedrock-cluster --region us-east-1
    kubectl get nodes

The node group bedrock-nodes should have three Ready nodes.

The application uses eleven Docker images built for linux/amd64 and tagged with the full Git commit SHA. The deploy.yml workflow builds and publishes all eleven images to Amazon ECR.

Deploy the application manually when required:

    cd ~/project-bedrock
    PREFIX=$(terraform -chdir=terraform output -raw ecr_repository_prefix)
    TAG=$(git rev-parse HEAD)

    REDIS=$(aws secretsmanager get-secret-value --secret-id project-bedrock/cart-redis --query SecretString --output text)

    helm upgrade --install onlineboutique ./helm-chart \
      -n online-boutique --create-namespace \
      -f helm/values-eks.yaml \
      --set images.repository="$PREFIX" \
      --set images.tag="$TAG" \
      --set cartDatabase.connectionString="$REDIS" \
      --wait --timeout 10m

    unset REDIS

Apply the Application Load Balancer Ingress:

    kubectl apply -f k8s/ingress.yaml

Retrieve the ALB hostname and test the application health endpoint:

    ALB=$(kubectl get ingress boutique-ingress -n online-boutique -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
    curl -f "http://$ALB/_healthz"

The health endpoint must return HTTP 200. Open the ALB address in a browser to test the shop, add a product to the cart, and complete checkout.

Monitoring is deployed through the kps Helm release in namespace monitoring. Grafana can be accessed using:

    kubectl port-forward -n monitoring svc/kps-grafana 3000:80

Open localhost port 3000 and inspect the Kubernetes / Compute Resources / Namespace (Pods) dashboard for namespace online-boutique.

The Terraform outputs are recorded in grading.json. Regenerate this file after infrastructure changes:

    cd ~/project-bedrock/terraform
    terraform output -json > ../grading.json

Never expose Redis credentials or other secret values in terminal logs, source code, or Git.

## Pipeline

Two GitHub Actions workflows automate infrastructure and application delivery.

**Terraform workflow: `.github/workflows/terraform.yml`**

- Runs on pull requests and pushes to main that modify terraform/.
- Authenticates to AWS using GitHub OIDC and the bedrock-github-actions IAM role.
- Runs terraform fmt -check, terraform validate and terraform plan on pull requests.
- Publishes the Terraform plan as a pull request comment beginning with `### Terraform plan`.
- Runs terraform apply -auto-approve on pushes to main through the protected production environment.

**Application workflow: `.github/workflows/deploy.yml`**

- Runs on pushes to main that modify src/, helm/ or k8s/, and supports manual execution.
- Builds all eleven service images for linux/amd64 in parallel.
- Pushes the images to Amazon ECR using the full Git commit SHA as the tag.
- Retrieves the Redis connection string from AWS Secrets Manager during deployment.
- Deploys Online Boutique with Helm and applies k8s/ingress.yaml.
- Checks the ALB health endpoint at /_healthz and fails if the response is not HTTP 200.

Both workflows use short-lived OIDC credentials. AWS access keys must not be stored in GitHub repository secrets or committed to Git.

## Teardown

At the end of each work session before the grading window opens, perform steps 1–3 below to remove the application ingress and Terraform-managed infrastructure and reduce AWS charges.

Before the instructor's grading window opens, restore the infrastructure with `terraform apply` and run the `deploy.yml` workflow. Keep the stack running throughout the entire announced grading window.

After your grade is published, perform steps 1–4. Step 4 is the permanent cleanup of the developer access key (if Terraform did not remove it) and the Terraform state bucket.

When teardown is authorised, follow this order:

1. Delete the Kubernetes Ingress and wait until its Application Load Balancer and associated security groups are removed.

       kubectl delete -f k8s/ingress.yaml

2. Uninstall the Helm releases:

       helm uninstall kps -n monitoring
       helm uninstall onlineboutique -n online-boutique
       helm uninstall aws-load-balancer-controller -n kube-system

3. Destroy the Terraform-managed infrastructure:

       cd ~/project-bedrock/terraform
       terraform destroy

4. Delete any remaining access key belonging to bedrock-dev-view if Terraform did not remove it. Then empty and delete the Terraform state bucket bedrock-tfstate-altsoebar0260303.

Never commit developer credentials, passwords, access keys, Terraform state, or secret values to the repository.
