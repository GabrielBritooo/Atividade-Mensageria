#!/usr/bin/env bash
# Cria as filas no ElasticMQ local usando a AWS CLI.
#   guias          fila principal, visibility timeout de 15 s (Passo 2 do roteiro)
#   guias-dlq      fila de mensagens mortas (opcional)
#   guias-com-dlq  fila com redrive: apos 3 recebimentos a mensagem vai para guias-dlq
set -euo pipefail

export AWS_ACCESS_KEY_ID=x AWS_SECRET_ACCESS_KEY=x AWS_DEFAULT_REGION=us-east-1
EP="--endpoint-url http://localhost:9324"

echo "== fila principal =="
aws sqs create-queue --queue-name guias --attributes VisibilityTimeout=15 $EP

echo "== DLQ (opcional) =="
DLQ_URL=$(aws sqs create-queue --queue-name guias-dlq $EP --query QueueUrl --output text)
DLQ_ARN=$(aws sqs get-queue-attributes --queue-url "$DLQ_URL" --attribute-names QueueArn \
  $EP --query Attributes.QueueArn --output text)
echo "DLQ: $DLQ_URL ($DLQ_ARN)"

REDRIVE="{\\\"deadLetterTargetArn\\\":\\\"$DLQ_ARN\\\",\\\"maxReceiveCount\\\":\\\"3\\\"}"
aws sqs create-queue --queue-name guias-com-dlq $EP \
  --attributes "{\"VisibilityTimeout\":\"15\",\"RedrivePolicy\":\"$REDRIVE\"}"

echo "== filas existentes =="
aws sqs list-queues $EP

echo "== atributos da fila guias =="
aws sqs get-queue-attributes --queue-url http://localhost:9324/000000000000/guias \
  --attribute-names VisibilityTimeout $EP
