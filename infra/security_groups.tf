# EC2 用。22番（SSH）は開けず、ログインは SSM Session Manager を使う
resource "aws_security_group" "web" {
  name        = "${var.project}-web-sg"
  description = "EC2: HTTP from my IP only"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${var.project}-web-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "web_http" {
  security_group_id = aws_security_group.web.id
  description       = "HTTP from my IP"
  cidr_ipv4         = var.my_ip
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

# SSM への接続、dnf・uv のダウンロード、RDS への接続に使う
resource "aws_vpc_security_group_egress_rule" "web_all" {
  security_group_id = aws_security_group.web.id
  description       = "All outbound"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# RDS 用。EC2（web-sg）からの DB 接続だけを許可する
resource "aws_security_group" "db" {
  name        = "${var.project}-db-sg"
  description = "RDS: MySQL from web-sg only"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${var.project}-db-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "db_mysql" {
  security_group_id            = aws_security_group.db.id
  description                  = "MySQL from web-sg"
  referenced_security_group_id = aws_security_group.web.id
  ip_protocol                  = "tcp"
  from_port                    = 3306
  to_port                      = 3306
}
