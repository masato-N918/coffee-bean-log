data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ec2" {
  name               = "${var.project}-ec2-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json
}

# SSM Session Manager でログインできるようにする
resource "aws_iam_role_policy_attachment" "ec2_ssm_core" {
  role       = aws_iam_role.ec2.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# Parameter Store から DB の接続情報を取得できるようにする（このプロジェクトのパラメータだけに限定）。
# SecureString の暗号化は AWS 管理キー（aws/ssm）のため、kms:Decrypt の許可は不要
data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "ec2_get_parameter" {
  statement {
    actions   = ["ssm:GetParameter"]
    resources = ["arn:aws:ssm:${var.region}:${data.aws_caller_identity.current.account_id}:parameter/${var.project}/*"]
  }
}

resource "aws_iam_role_policy" "ec2_get_parameter" {
  name   = "${var.project}-get-parameter"
  role   = aws_iam_role.ec2.id
  policy = data.aws_iam_policy_document.ec2_get_parameter.json
}

resource "aws_iam_instance_profile" "ec2" {
  name = "${var.project}-ec2-profile"
  role = aws_iam_role.ec2.name
}
