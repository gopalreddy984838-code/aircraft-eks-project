# Aircraft Management — AWS EKS deployment

## AWS naming and region

The supplied Terraform topology is retained and the region remains `ap-south-1`. Resource names are adapted to the project:

- VPC: `aircraft-management-vpc`
- ECR repository: `aircraft-management`
- EKS cluster: `aircraft-management-eks`
- GitHub Actions IAM role: `github-aircraft-management-deploy-role`
- EKS access policy role is the GitHub Actions role above

## Before Terraform apply — important

Changing physical AWS names is not just a label change for every resource. In particular, changing the EKS cluster name and ECR repository name creates new resources and may leave old resources behind or cause replacement. If the old `streamlit-eks` cluster and `streamlit-demo` ECR repository already exist and are managed by the current Terraform state, do not run `terraform apply` blindly. First back up the state and inspect `terraform plan`. Plan a migration (new cluster/repository, deploy, verify, then retire old resources) or use Terraform state/import/moved-state operations as appropriate. The VPC module name is primarily a tag/name change, but still inspect the plan.

The GitHub OIDC provider may already exist in the AWS account. A second provider for the same issuer can fail; import/reuse the existing provider if Terraform reports it already exists.

## Terraform setup

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with the exact GitHub owner and repository
terraform init
terraform fmt -recursive
terraform validate
terraform plan
```

Only apply after reviewing the plan and confirming the resource migration impact.

## GitHub Actions secrets

Configure these repository Actions secrets:

- `AWS_ROLE_ARN`: value of Terraform output `github_role_arn`
- `AI_CREDITS_API_KEY`: AI Credits API key
- `AI_CREDITS_BASE_URL`: AI Credits OpenAI-compatible base URL

The workflow builds and pushes both images to the same ECR repository using separate tags, then deploys them to the EKS cluster.

## Deploy workflow

The workflow expects the repository root to contain `backend/`, `frontend/`, `k8s/`, and `.github/workflows/deploy.yml`. Push to `main` or run it manually.

The frontend is public through a Kubernetes `LoadBalancer` service. Nginx proxies `/api/*` to the backend `ClusterIP` service and strips the `/api` prefix. The backend does not need a public load balancer.

## Verify

```bash
kubectl get nodes
kubectl get all -n aircraft-management
kubectl get svc aircraft-management-frontend -n aircraft-management
kubectl logs deployment/aircraft-management-backend -n aircraft-management
```

Wait for the frontend service `EXTERNAL-IP` to become an AWS load balancer hostname.
