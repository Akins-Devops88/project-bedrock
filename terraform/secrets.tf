# Secrets Manager secret for the Online Boutique cart
resource "aws_secretsmanager_secret" "redis" {
  name        = "project-bedrock/cart-redis"
  description = "Redis connection string for the Online Boutique cart service"

  tags = {
    Name = "project-bedrock-cart-redis"
  }
}

# Store the ElastiCache endpoint and Redis port
resource "aws_secretsmanager_secret_version" "redis" {
  secret_id = aws_secretsmanager_secret.redis.id

  secret_string = format(
    "%s:6379",
    aws_elasticache_cluster.redis.cache_nodes[0].address
  )
}
