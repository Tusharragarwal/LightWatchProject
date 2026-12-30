# LightWatch – GitHub Application V1 and V2

LightWatch is a static streetlight maintenance reporting application deployed on Microsoft Azure. It supports reporting streetlight faults, tracking maintenance status, and assigning repair priority with an automatically calculated deadline.

The project demonstrates application testing, Terraform infrastructure validation, GitHub Actions CI/CD, Azure Blob release storage, Managed Identity authentication, deployment health checks, rollback, and monitoring.

## Application features

### V1
- Report streetlight faults by asset ID, zone, and fault type.
- Prevent duplicate active reports for the same asset.
- Resolve reports and filter open/resolved records.
- Persist browser data using localStorage.
- Provide `/health.json` and `/version.json` endpoints.

### V2
- Adds High, Medium, and Low maintenance priorities.
- Automatically calculates a repair deadline when a report is created.
- Preserves existing V1 browser records and application behaviour.
- Displays priority and repair deadline in the maintenance table.

Current application release: **2.0.0**.

The configured deadline intervals are 24 hours for High, 72 hours for Medium, and 168 hours for Low priority.

## Technology stack

- Frontend: HTML, CSS, JavaScript
- Application tests: Node.js built-in test runner
- Cloud platform: Microsoft Azure
- Infrastructure as Code: Terraform
- Web server: Nginx on Ubuntu
- CI/CD: GitHub Actions
- Release storage: Private Azure Blob Storage
- Authentication: GitHub OIDC and Azure Managed Identity
- Monitoring: Prometheus, Blackbox Exporter, Node Exporter, Grafana

## Repository structure

```text
.
├── .github/
│   └── workflows/
│       └── ci-cd.yml
├── scripts/
│   └── configure-vm.sh
├── site/
│   ├── app.js
│   ├── health.json
│   ├── index.html
│   ├── logic.js
│   ├── styles.css
│   └── version.json
├── terraform/
│   └── environments/
│       └── dev/
├── tests/
│   └── logic.test.js
└── README.md
```

## Run locally

Requirements: Node.js 24 and Python 3.

```bash
node --test tests/logic.test.js
node --check site/app.js
node --check site/logic.js
python3 -m http.server 8000 --bind 127.0.0.1 --directory site
```

Open `http://127.0.0.1:8000/` in a browser. Stop the local server with `Ctrl+C`.

## Azure infrastructure

The project uses an Ubuntu VM in the Azure resource group `RG-Birlasoft35`, in `centralindia`.

Terraform source is located in `terraform/environments/dev`.

Validate Terraform:

```bash
terraform fmt -check -recursive terraform/
terraform -chdir=terraform/environments/dev init -backend=false
terraform -chdir=terraform/environments/dev validate
```

Do not run `terraform apply` unless the current Azure resources and Terraform state have first been checked and reconciled.

## CI/CD pipeline

Workflow: `.github/workflows/ci-cd.yml`

The workflow runs on pushes to `main` and `feature/terraform-infrastructure`, and on pull requests targeting `main`.

Pipeline stages:
1. Validate the application with Node.js tests, JavaScript syntax checks, JSON checks, and an HTTP smoke test.
2. Stamp the release commit, create a ZIP package, and generate a SHA256 checksum.
3. Validate Terraform formatting and configuration.
4. Authenticate to Azure using GitHub OIDC.
5. Upload the release package and checksum to private Azure Blob Storage.
6. Invoke the Azure VM deployment using Azure Run Command.
7. The VM uses its attached Managed Identity to download the release, verify its checksum, extract it, and activate it behind Nginx.
8. Run an internal HTTP health check. If activation or health validation fails after the previous release has been saved, the deployment script attempts to restore the previous release.

Required GitHub repository variables:
- `AZURE_CLIENT_ID`
- `AZURE_TENANT_ID`
- `AZURE_SUBSCRIPTION_ID`
- `AZURE_STORAGE_ACCOUNT`
- `AZURE_STORAGE_CONTAINER`

The Azure identity and federated credentials must be configured for the repository and the branches used by the workflow. The VM Managed Identity requires permission to read the release blobs.

## Deployment and private access

The website and monitoring services are configured for private access. Use an SSH tunnel to access the VM services from an environment that can reach the VM over SSH.

Example tunnel:

```bash
ssh -i ~/.ssh/lightwatch_key \
  -L 8081:127.0.0.1:80 \
  -L 3002:127.0.0.1:3000 \
  lightwatchadmin@<VM_PUBLIC_IP>
```

Then open:
- Website: `http://127.0.0.1:8081`
- Grafana: `http://127.0.0.1:3002`

Replace `<VM_PUBLIC_IP>` with the current Azure VM public IP. Keep the SSH session running while using the tunnel.

## Monitoring

Prometheus collects metrics from the configured exporters and probes the website using Blackbox Exporter. Grafana provides dashboards for:
- CPU usage
- RAM usage
- Disk usage
- Website availability
- HTTP response time
- HTTP probe failures

Configured alert rules cover website availability, high CPU, high RAM, high disk usage, and high HTTP response time.

## Rollback

The deployment script saves the currently active website before activating a new release. If Nginx validation or the application health check fails, it attempts to restore the previous release.

Manual rollback should only be performed after verifying the exact previous release path and current active symlink. Never remove release directories as part of a rollback test.

## Tests and verification

Run application tests:

```bash
node --test tests/logic.test.js
```

Check the deployed application from the VM:

```bash
curl --fail --silent http://127.0.0.1/health.json
cat /var/www/html/version.json
```

A healthy application returns:

```json
{
  "status": "ok",
  "service": "lightwatch"
}
```

## Notes

- The application is a static frontend and does not use a backend database.
- Maintenance records are stored in browser localStorage and are local to that browser and origin.
- Docker is not required for this project.
- Do not commit private keys, access tokens, or other credentials.
- Capture screenshots of successful CI/CD runs, the deployed V1/V2 application, monitoring dashboards, alerts, and rollback evidence for the project demonstration.
