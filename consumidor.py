"""Consumidor da fila de guias de transporte do Rota Vital.

Retira mensagens da fila, gera a guia e SO DEPOIS de processar com sucesso
apaga a mensagem (confirmacao). Se o processamento falhar, a mensagem nao e
apagada: ela fica invisivel durante o visibility timeout e depois volta.

Variaveis de ambiente (opcionais):
  SQS_ENDPOINT  endereco da fila (padrao: ElasticMQ local). Vazio = AWS real.
  QUEUE_NAME    nome da fila (padrao: guias)
"""
import json
import os
from datetime import datetime

import boto3

ENDPOINT = os.getenv("SQS_ENDPOINT", "http://localhost:9324")
QUEUE_NAME = os.getenv("QUEUE_NAME", "guias")

if ENDPOINT:
    # Caminho A: ElasticMQ aceita qualquer credencial.
    sqs = boto3.client(
        "sqs", endpoint_url=ENDPOINT, region_name="us-east-1",
        aws_access_key_id="x", aws_secret_access_key="x")
else:
    # Caminho B: credenciais e regiao vem do `aws configure`.
    sqs = boto3.client("sqs")

url = sqs.get_queue_url(QueueName=QUEUE_NAME)["QueueUrl"]
PID = os.getpid()


def agora():
    return datetime.now().strftime("%H:%M:%S")


def processar(pedido):
    if "requisicaoId" not in pedido:
        raise ValueError("mensagem sem requisicaoId")
    print(f"[{agora()}] PID {PID} guia G-{pedido['requisicaoId']} {pedido.get('hospital')}",
          flush=True)


print(f"[{agora()}] consumidor PID {PID} ouvindo {url}", flush=True)

try:
    while True:
        resp = sqs.receive_message(
            QueueUrl=url, MaxNumberOfMessages=10, WaitTimeSeconds=10,
            MessageSystemAttributeNames=["ApproximateReceiveCount"])
        for m in resp.get("Messages", []):
            try:
                processar(json.loads(m["Body"]))
                # Confirmacao: so apaga depois que o processamento deu certo.
                sqs.delete_message(QueueUrl=url, ReceiptHandle=m["ReceiptHandle"])
            except Exception as e:
                print(f"[{agora()}] PID {PID} falhou; volta para a fila: {e} {m.get('Attributes')}",
                      flush=True)
except KeyboardInterrupt:
    # Ctrl+C: encerra sem traceback. O que nao foi apagado continua na fila.
    print(f"\n[{agora()}] consumidor PID {PID} encerrado", flush=True)
