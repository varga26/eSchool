data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_vpc" "eschool_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = {
    Name = "eschool-vpc"
  }
}

resource "aws_internet_gateway" "gw" {
  vpc_id = aws_vpc.eschool_vpc.id
  tags = {
    Name = "eschool-igw"
  }
}

resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.eschool_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.gw.id
  }

  tags = {
    Name = "eschool-public-rt"
  }
}

resource "aws_subnet" "public_subnet" {
  vpc_id                  = aws_vpc.eschool_vpc.id
  cidr_block              = "10.0.1.0/24"
  map_public_ip_on_launch = true
  availability_zone       = "us-east-1a"
  tags = {
    Name = "eschool-public-subnet"
  }
}

resource "aws_route_table_association" "public_assoc" {
  subnet_id      = aws_subnet.public_subnet.id
  route_table_id = aws_route_table.public_rt.id
}

resource "aws_security_group" "app_sg" {
  name        = "eschool_app_sg"
  description = "Security group for eSchool web application"
  vpc_id      = aws_vpc.eschool_vpc.id

  ingress {
    description = "SSH from anywhere"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "Tomcat from anywhere"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "eschool-app-sg"
  }
}

resource "aws_security_group" "db_sg" {
  name        = "eschool_db_sg"
  description = "Security group for MySQL database"
  vpc_id      = aws_vpc.eschool_vpc.id

  ingress {
    description = "SSH from anywhere"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "MySQL from App SG"
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    security_groups = [aws_security_group.app_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "eschool-db-sg"
  }
}

resource "aws_key_pair" "eschool_key" {
  key_name   = "eschool-key"
  public_key = file("${path.module}/eschool-key.pub")
}

# IAM Role for EC2 instances to access Secrets Manager
resource "aws_iam_role" "eschool_ec2_role" {
  name = "eschool_ec2_role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_policy" "eschool_secrets_policy" {
  name        = "eschool_secrets_policy"
  description = "Allow EC2 to read DB credentials from Secrets Manager"
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action   = ["secretsmanager:GetSecretValue"]
        Effect   = "Allow"
        Resource = "*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "eschool_ec2_role_attach" {
  role       = aws_iam_role.eschool_ec2_role.name
  policy_arn = aws_iam_policy.eschool_secrets_policy.arn
}

resource "aws_iam_instance_profile" "eschool_ec2_profile" {
  name = "eschool_ec2_profile"
  role = aws_iam_role.eschool_ec2_role.name
}

resource "aws_instance" "app_instance" {
  ami           = data.aws_ami.ubuntu.id
  instance_type = "t3.micro"
  subnet_id     = aws_subnet.public_subnet.id
  vpc_security_group_ids = [aws_security_group.app_sg.id]
  key_name      = aws_key_pair.eschool_key.key_name
  iam_instance_profile = aws_iam_instance_profile.eschool_ec2_profile.name

  tags = {
    Name = "eschool-app-instance"
  }
}

resource "aws_instance" "db_instance" {
  ami           = data.aws_ami.ubuntu.id
  instance_type = "t3.micro"
  subnet_id     = aws_subnet.public_subnet.id
  vpc_security_group_ids = [aws_security_group.db_sg.id]
  key_name      = aws_key_pair.eschool_key.key_name
  iam_instance_profile = aws_iam_instance_profile.eschool_ec2_profile.name

  tags = {
    Name = "eschool-db-instance"
  }
}

output "app_public_ip" {
  value = aws_instance.app_instance.public_ip
}

output "db_public_ip" {
  value = aws_instance.db_instance.public_ip
}

output "db_private_ip" {
  value = aws_instance.db_instance.private_ip
}
