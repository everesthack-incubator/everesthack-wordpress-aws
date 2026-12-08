> [!WARNING]
> **This repository is archived and no longer maintained.**
>
> This Terraform code deployed the WordPress website for [Everest Hack](https://everest-hack.devfolio.co/overview) on AWS ahead of the event ([archived copy of the site](https://web.archive.org/web/20200821042429/https://www.everest-hack.com/)). Everest Hack is a 36-hour hackathon held in Kathmandu, Nepal (Jul 19–21, 2019), where designers, programmers, problem solvers and entrepreneurs build solutions for societies and companies.
>
> The code targets Terraform `~> 0.12` and AWS provider `~> 3.0` and has not been updated since 2020. It is unlikely to work as-is with current tooling and is kept for reference only. Issues and pull requests are not accepted.

## Usage

The state lives in S3; the backend block is left empty so the bucket is chosen at init time.

```sh
terraform init \
  -backend-config="bucket=<state-bucket>" \
  -backend-config="key=wordpress/terraform.tfstate" \
  -backend-config="region=ap-southeast-1" \
  -backend-config="profile=<aws-profile>"

terraform apply -var-file=terraform.tfvars
```

Minimal `terraform.tfvars` (kept out of git by `.gitignore`):

```hcl
aws_profile       = "<aws-profile>"
instance_ami      = "ami-xxxxxxxx" # Bitnami WordPress AMI for the region
db_instance_name  = "eh-wordpress"
db_password       = "<strong password>"
public_key        = "ssh-rsa AAAA..."
route53_zone      = "example.com"
domain_name       = "example.com"
ssh_allowed_cidrs = ["203.0.113.10/32"]
```

On first boot a worker copies the AMI's WordPress database into RDS and its `wp-content` onto EFS, if they are still empty; later workers reuse them. Reach the workers through the bastion at the `bastion_ip` output. Before `terraform destroy`, set `db_deletion_protection = false` and apply.

## Requirements
<!-- ALL-CONTRIBUTORS-BADGE:START - Do not remove or modify this section -->
[![All Contributors](https://img.shields.io/badge/all_contributors-1-orange.svg?style=flat-square)](#contributors-)
<!-- ALL-CONTRIBUTORS-BADGE:END -->

| Name | Version |
|------|---------|
| terraform | ~> 0.12 |
| aws | ~> 3.0 |
| random | >= 2.2 |
| template | ~> 2.1 |

## Providers

| Name | Version |
|------|---------|
| aws | ~> 3.0 |
| random | >= 2.2 |
| template | ~> 2.1 |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| aws\_profile | AWS Profile Name | `string` | n/a | yes |
| aws\_region | AWS Region | `string` | `"ap-southeast-1"` | no |
| azs | List of availability zones from the AWS Region | `list(string)` | <pre>[<br>  "ap-southeast-1a",<br>  "ap-southeast-1b",<br>  "ap-southeast-1c"<br>]</pre> | no |
| cidr | Primary CIDR block of the VPC | `string` | `"10.0.0.0/16"` | no |
| cpu\_target\_value | Average worker CPU utilization (%) the autoscaling policy keeps the group at | `number` | `60` | no |
| db\_create | Create AWS RDS mysql db | `bool` | `true` | no |
| db\_deletion\_protection | Protect the RDS instance from deletion (set to false before destroying) | `bool` | `true` | no |
| db\_instance\_name | Database instance name for mysql db | `string` | n/a | yes |
| db\_instance\_type | RDS instance type | `string` | `"db.t3.micro"` | no |
| db\_multi\_az | Run the RDS instance in multiple availability zones | `bool` | `true` | no |
| db\_name | RDS mysql database name | `string` | `"bitnami_wordpress"` | no |
| db\_password | RDS password for mysql user | `string` | n/a | yes |
| db\_user | RDS mysql username | `string` | `"bn_wordpress"` | no |
| domain\_name | Domain name of the wordpress setup to be deployed (To be added to Route53 Zone) | `string` | n/a | yes |
| environment | Application deployment environment (dev/staging/prod) | `string` | `"prod"` | no |
| instance\_ami | Bitnami Wordpress AMI (must support ENA for t3 instances) | `string` | n/a | yes |
| instance\_type | Workergroup instance type (t3 runs in unlimited credit mode, so CPU-based scaling is not capped by credits) | `string` | `"t3.micro"` | no |
| owner | Ownership label | `string` | `"eh"` | no |
| private\_subnets | List of private subnets (derived from primary CIDR) | `list(string)` | <pre>[<br>  "10.0.1.0/24",<br>  "10.0.2.0/24",<br>  "10.0.3.0/24"<br>]</pre> | no |
| public\_key | SSH public key to be added to ~/.ssh/authorized_keys | `string` | n/a | yes |
| public\_subnets | List of public subnets (derived from primary CIDR) | `list(string)` | <pre>[<br>  "10.0.101.0/24",<br>  "10.0.102.0/24",<br>  "10.0.103.0/24"<br>]</pre> | no |
| route53\_zone | Route53 zone | `string` | n/a | yes |
| single\_nat\_gateway | Use one shared NAT gateway instead of one per availability zone | `bool` | `false` | no |
| ssh\_allowed\_cidrs | CIDR blocks allowed to SSH into the bastion | `list(string)` | n/a | yes |
| worker\_max\_size | Maximum number of wordpress workers | `number` | `5` | no |
| worker\_min\_size | Minimum number of wordpress workers | `number` | `2` | no |
| worker\_spot\_price | Max spot price for wordpress workers (empty for on-demand instances) | `string` | `""` | no |

## Outputs

| Name | Description |
|------|-------------|
| bastion\_ip | Elastic IP of the bastion host |
| template | Rendered template file (used in Workergroup), sensitive |
| www | Route 53 record of the Wordpress deployed |

## Contributors

<!-- ALL-CONTRIBUTORS-LIST:START - Do not remove or modify this section -->
<!-- prettier-ignore-start -->
<!-- markdownlint-disable -->
<table>
  <tr>
    <td align="center"><a href="https://www.thapabishwa.de/"><img src="https://avatars1.githubusercontent.com/u/15176360?v=4?s=100" width="100px;" alt=""/><br /><sub><b>Bishwa Thapa</b></sub></a><br /><a href="#question-thapabishwa" title="Answering Questions">💬</a> <a href="https://github.com/everesthack-incubator/infrastructure-incubator/commits?author=thapabishwa" title="Documentation">📖</a> <a href="#infra-thapabishwa" title="Infrastructure (Hosting, Build-Tools, etc)">🚇</a> <a href="#maintenance-thapabishwa" title="Maintenance">🚧</a> <a href="#mentoring-thapabishwa" title="Mentoring">🧑‍🏫</a> <a href="#projectManagement-thapabishwa" title="Project Management">📆</a> <a href="#talk-thapabishwa" title="Talks">📢</a> <a href="https://github.com/everesthack-incubator/infrastructure-incubator/commits?author=thapabishwa" title="Tests">⚠️</a> <a href="#tool-thapabishwa" title="Tools">🔧</a> <a href="https://github.com/everesthack-incubator/infrastructure-incubator/commits?author=thapabishwa" title="Code">💻</a> <a href="#ideas-thapabishwa" title="Ideas, Planning, & Feedback">🤔</a> <a href="#research-thapabishwa" title="Research">🔬</a></td>
  </tr>
</table>

<!-- markdownlint-restore -->
<!-- prettier-ignore-end -->

<!-- ALL-CONTRIBUTORS-LIST:END -->