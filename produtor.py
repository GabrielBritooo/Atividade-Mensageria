"""Produtor: publica 20 pedidos validos e 1 invalido (sem requisicaoId).

Variaveis de ambiente (opcionais):
  SQS_ENDPOINT  endereco da fila (padrao: ElasticMQ local). Vazio = AWS real.
  QUEUE_NAME    nome da fila (padrao: guias)
"""
import json
import os

import boto3

ENDPOINT = os.getenv("SQS_ENDPOINT", "http://localhost:9324")
QUEUE_NAME = os.getenv("QUEUE_NAME", "guias")

if ENDPOINT:
    sqs = boto3.client(
        "sqs", endpoint_url=ENDPOINT, region_name="us-east-1",
        aws_access_key_id="x", aws_secret_access_key="x")
else:
    sqs = boto3.client("sqs")

url = sqs.get_queue_url(QueueName=QUEUE_NAME)["QueueUrl"]

for i in range(1, 21):
    pedido = {"requisicaoId": f"R-{i:03d}", "hospital": "H-Recife"}
    sqs.send_message(QueueUrl=url, MessageBody=json.dumps(pedido))

# Mensagem invalida: sem requisicaoId, o consumidor vai falhar ao processar.
sqs.send_message(QueueUrl=url, MessageBody=json.dumps({"hospital": "H-Recife"}))
print(f"21 mensagens enviadas para {QUEUE_NAME}")
