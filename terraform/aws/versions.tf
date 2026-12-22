terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    # Used only to read the EKS OIDC issuer thumbprint for IRSA.
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }

  # Remote state is intentionally NOT active in this repo.
  # See backend.tf.example for the S3 + DynamoDB setup to enable
  # before the first real apply. Local state is fine for `validate`,
  # dangerous for anything shared.
}
