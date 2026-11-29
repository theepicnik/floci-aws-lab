terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region                      = "us-east-1"
  access_key                  = "test"
  secret_key                  = "test"
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true

  endpoints {
    ec2 = "http://localhost:4566"
  }
}

resource "aws_instance" "nikhil-ec2" {
  ami           = "ami-alpine"
  instance_type = "t3.micro"

  tags = {
    Name = "nikhil-ec2"
  }
}

resource "aws_instance" "kd-ec2" {
  ami           = "ami-alpine"
  instance_type = "t3.micro"

  tags = {
    Name = "kd-ec2"
  }
}