resource "aws_vpc" "vpc" {
  cidr_block                       = "10.0.0.0/16"
  enable_dns_hostnames             = true
  assign_generated_ipv6_cidr_block = true

  tags = { Name = "main-vpc" }
}


resource "aws_subnet" "services_v6internet" {
  vpc_id                          = aws_vpc.vpc.id
  cidr_block                      = "10.0.1.0/24"
  assign_ipv6_address_on_creation = true
  ipv6_cidr_block                 = cidrsubnet(aws_vpc.vpc.ipv6_cidr_block, 8, 1)
  availability_zone               = "us-east-2a"

  tags = { Name = "services-v6internet" }
}

resource "aws_internet_gateway" "gateway" {
  vpc_id = aws_vpc.vpc.id
}

resource "aws_egress_only_internet_gateway" "egress" {
  vpc_id = aws_vpc.vpc.id
}

resource "aws_route_table" "t" {
  vpc_id = aws_vpc.vpc.id

  tags = {
    Name = "V6Internet"
  }
}

resource "aws_route" "v6_internet" {
  route_table_id              = aws_route_table.t.id
  destination_ipv6_cidr_block = "::/0"
  egress_only_gateway_id      = aws_egress_only_internet_gateway.egress.id
}

resource "aws_route_table_association" "v6_internet" {
  subnet_id      = aws_subnet.services_v6internet.id
  route_table_id = aws_route_table.t.id
}
