locals {
  name = "m11-checkout-g2test"
}

# Public SSM parameter that always points at the current Amazon Linux 2023 AMI.
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

data "aws_availability_zones" "available" {
  state = "available"
}

# culiops-sandbox has no default VPC, so the stack brings its own.
resource "aws_vpc" "main" {
  cidr_block = "10.42.0.0/16"
  tags       = { Name = local.name }
}

resource "aws_subnet" "a" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.42.1.0/24"
  availability_zone = data.aws_availability_zones.available.names[0]
  tags              = { Name = local.name }
}

resource "aws_launch_template" "checkout" {
  name          = local.name
  image_id      = data.aws_ssm_parameter.al2023.value
  instance_type = "t3.micro"
}

# desired_capacity = 0: the group never launches an instance, so the demo costs nothing.
resource "aws_autoscaling_group" "checkout" {
  name                = local.name
  vpc_zone_identifier = [aws_subnet.a.id]

  min_size         = 0
  desired_capacity = 0
  max_size         = 12

  health_check_type         = "EC2"
  health_check_grace_period = 120

  launch_template {
    id      = aws_launch_template.checkout.id
    version = "$Latest"
  }
}
