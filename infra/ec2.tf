# 最新の Amazon Linux 2023（Arm）の AMI を取得する
data "aws_ssm_parameter" "al2023_arm64" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

resource "aws_key_pair" "main" {
  key_name   = "${var.project}-key"
  public_key = file(pathexpand(var.ssh_public_key_path))
}

resource "aws_instance" "app" {
  ami                    = data.aws_ssm_parameter.al2023_arm64.value
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.web.id]
  iam_instance_profile   = aws_iam_instance_profile.ec2.name
  key_name               = aws_key_pair.main.key_name

  user_data = templatefile("${path.module}/user_data.sh", {
    region                 = var.region
    database_url_parameter = aws_ssm_parameter.database_url.name
  })
  user_data_replace_on_change = true

  # user_data で Parameter Store を読むため、権限が付いてから起動する
  # （パラメータ自体は上の参照で先に作られる。RDS の完成を待ってから起動することになる）
  depends_on = [aws_iam_role_policy.ec2_get_parameter]

  root_block_device {
    volume_type = "gp3"
    volume_size = 8
    encrypted   = true
  }

  # インスタンスメタデータは IMDSv2 のみ許可する
  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name = "${var.project}-app"
  }
}
