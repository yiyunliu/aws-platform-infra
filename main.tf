terraform {
  backend "s3" {
    bucket       = "tfstate-875378933444-us-east-2-an"
    key          = "platform/terraform.tfstate"
    region       = "us-east-2"
    use_lockfile = true
  }
}

provider "aws" {
  region = "us-east-2"
}

provider "github" {
  owner = "yiyunliu"
}

resource "aws_iam_openid_connect_provider" "github_idp" {
  url = "https://token.actions.githubusercontent.com"

  client_id_list = [
    "sts.amazonaws.com",
  ]
}

data "github_user" "yiyun" {
  username = "yiyunliu"
}

data "github_repository" "homepage" {
  full_name = "${data.github_user.yiyun.login}/homepage"
}

locals {
  homepage_sub_prefix = "repo:${data.github_user.yiyun.login}@${data.github_user.yiyun.id}/${data.github_repository.homepage.name}@${data.github_repository.homepage.repo_id}"
}

# home page ci pipeline
# allow the main runner of the homepage repo to assume the role homepage_deploy_role
data "aws_iam_policy_document" "homepage_trust" {
  statement {
    actions = [
      "sts:AssumeRoleWithWebIdentity",
    ]
    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github_idp.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["${local.homepage_sub_prefix}:ref:refs/heads/main"]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "homepage" {
  name               = "homepage_deploy_role"
  assume_role_policy = data.aws_iam_policy_document.homepage_trust.json
}

data "aws_s3_bucket" "b" {
  bucket = "info-page-875378933444-us-east-2-an"
}

data "aws_cloudfront_distribution" "homepage" {
  id = "E5UONR5A5PR6M"
}

# give homepage_deploy_role permission to deploy to the S3 bucket
data "aws_iam_policy_document" "homepage_perm" {
  # storing stuff onto the bucket
  statement {
    actions = [
      "s3:ListBucket",
    ]
    resources = [
      data.aws_s3_bucket.b.arn,
    ]
  }
  statement {
    actions = [
      "s3:PutObject",
      "s3:PutObjectAcl",
      "s3:DeleteObject",
    ]
    resources = [
      "${data.aws_s3_bucket.b.arn}/*",
    ]
  }

  # invalidating cache
  statement {
    actions = [
      "cloudfront:GetDistribution",
      "cloudfront:CreateInvalidation",
    ]
    resources = [
      data.aws_cloudfront_distribution.homepage.arn
    ]
  }
}

resource "aws_iam_policy" "homepage" {
  name        = "allow_gh_deploy_homepage"
  path        = "/github-actions/"
  description = "Policy that allows the github action runner of the main branch of yiyunliu/homepage to deploy the built site to the S3 bucket and invalidate Cloudfront's cache"
  policy      = data.aws_iam_policy_document.homepage_perm.json
}

resource "aws_iam_role_policy_attachments_exclusive" "homepage" {
  role_name   = aws_iam_role.homepage.name
  policy_arns = [aws_iam_policy.homepage.arn]
}
